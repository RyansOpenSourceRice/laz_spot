with Ada.Command_Line;
with Ada.Directories;
with Ada.Text_IO; use Ada.Text_IO;
with Interfaces; use Interfaces;
with Las_Spot.Evlr;
with Las_Spot.Header;
with Las_Spot.IO;
with Las_Spot.Types; use Las_Spot.Types;
with Las_Spot.Validate;
with Las_Spot.Vlr;
with Laz_Spot.File_Info;
with Laz_Spot.Reader;

--  laz_decompress IN.laz OUT.las -- stream-decompress to a valid
--  LAS 1.4 file.  The LAZ Special VLR is removed, the compression
--  marker is cleared, non-LAZ VLRs and EVLRs are copied, and point
--  data is written in batches through Laz_Spot.Reader.
procedure Laz_Decompress is
   type Reader_Access is access Laz_Spot.Reader.Reader;

   In_Path  : constant String :=
     (if Ada.Command_Line.Argument_Count >= 1
      then Ada.Command_Line.Argument (1) else "");
   Out_Path : constant String :=
     (if Ada.Command_Line.Argument_Count >= 2
      then Ada.Command_Line.Argument (2) else "");
   Info     : Laz_Spot.File_Info.Info;
   H        : Las_Spot.Header.Public_Header;
   New_H    : Las_Spot.Header.Public_Header;
   V        : Las_Spot.Vlr.Vlr_Header;
   E        : Las_Spot.Evlr.Evlr_Header;
   Ok       : Boolean := True;

   Vlr_Bytes  : Unsigned_64 := 0;
   Vlr_Out    : Unsigned_32 := 0;
   Points_Off : Unsigned_64 := 0;
   Total      : Unsigned_64 := 0;
   Rec        : Natural := 0;
   Evlr_In    : Unsigned_64 := 0;
   Evlr_Out   : Unsigned_64 := 0;
   Evlr_End   : Unsigned_64 := 0;
   Wdp_Found  : Boolean := False;

   procedure Fail (Msg : String) is
   begin
      Put_Line (Standard_Error, Msg);
      Ada.Command_Line.Set_Exit_Status (1);
   end Fail;

   procedure Copy_Bytes
     (From : Unsigned_64; To_At : Unsigned_64; Len : Unsigned_64)
   is
      Buf : Byte_Buffer (0 .. 65_535) := [others => 0];
      Pos : Unsigned_64 := 0;
      Take : Natural := 0;
   begin
      while Pos < Len loop
         if Len - Pos > Unsigned_64 (Buf'Length) then
            Take := Buf'Length;
         else
            Take := Natural (Len - Pos);
         end if;
         if not Las_Spot.IO.Read_Raw_At
           (In_Path, From + Pos, Buf (0 .. Take - 1))
         then
            Ok := False;
            return;
         end if;
         if not Las_Spot.IO.Write_Raw_At
           (Out_Path, To_At + Pos, Buf (0 .. Take - 1))
         then
            Ok := False;
            return;
         end if;
         Pos := Pos + Unsigned_64 (Take);
      end loop;
   end Copy_Bytes;

begin
   if Ada.Command_Line.Argument_Count /= 2 then
      Put_Line (Standard_Error, "usage: laz_decompress IN.laz OUT.las");
      Ada.Command_Line.Set_Exit_Status (2);
      return;
   end if;

   if In_Path = Out_Path then
      Fail ("input and output paths are the same");
      return;
   end if;

   Laz_Spot.File_Info.Read (In_Path, Info, Ok);
   if not Ok or else not Info.Has_Laz_Vlr then
      Fail ("not a supported LAZ 1.4 file");
      return;
   end if;

   H := Info.Header;
   New_H := H;
   Total := Laz_Spot.File_Info.Point_Count (Info);
   Rec := Natural (H.Point_Rec_Length);

   --  Count non-LAZ VLRs and the new point-data offset.
   if H.VLR_Count > 0 then
      for I in 0 .. Natural (H.VLR_Count) - 1 loop
         if not Las_Spot.IO.Read_Vlr_Header (In_Path, H, I, V) then
            Fail ("cannot read VLR header");
            return;
         end if;
         if V.User_Id = Las_Spot.Validate.Laz_User_Id
           and then V.Record_Id = Las_Spot.Validate.Laz_Record_Id
         then
            null;
         else
            Vlr_Bytes := Vlr_Bytes + 54 + Unsigned_64 (V.Data_Length);
            Vlr_Out := Vlr_Out + 1;
         end if;
      end loop;
   end if;
   Points_Off := Unsigned_64 (H.Header_Size) + Vlr_Bytes;
   if Points_Off > Unsigned_64 (Unsigned_32'Last) then
      Fail ("output point offset exceeds 32 bits");
      return;
   end if;
   New_H.Offset_To_Points := Unsigned_32 (Points_Off);
   New_H.VLR_Count := Vlr_Out;
   New_H.EVLR_Offset := 0;
   New_H.Waveform_Offset := H.Waveform_Offset;

   --  Locate the new EVLR area and, if present, the internal WDP
   --  EVLR payload offset.
   if Total > (Unsigned_64'Last - Points_Off) / Unsigned_64 (Rec) then
      Fail ("point block size overflows 64 bits");
      return;
   end if;
   Evlr_In := H.EVLR_Offset;
   Evlr_Out := Points_Off + Total * Unsigned_64 (Rec);
   Evlr_End := Evlr_Out;
   if H.EVLR_Count > 0 then
      New_H.EVLR_Offset := Evlr_Out;
      for I in 0 .. Natural (H.EVLR_Count) - 1 loop
         if not Las_Spot.IO.Read_Evlr_Header (In_Path, H, I, E) then
            Fail ("cannot read EVLR header");
            return;
         end if;
         if E.User_Id = Las_Spot.Types.To_User_Id ("LASF_Spec")
           and then E.Record_Id = 65_535
         then
            New_H.Waveform_Offset := Evlr_Out + 60;
            Wdp_Found := True;
         end if;
         Evlr_Out := Evlr_Out + 60 + E.Data_Length;
      end loop;
      Evlr_End := Evlr_Out;
   end if;
   if not Wdp_Found and then H.Waveform_Offset /= 0 then
      --  External waveform data keeps its original offset.
      New_H.Waveform_Offset := H.Waveform_Offset;
   end if;

   if Ada.Directories.Exists (Out_Path) then
      Ada.Directories.Delete_File (Out_Path);
   end if;
   if not Las_Spot.IO.Write_Header (Out_Path, New_H) then
      Fail ("cannot write output header");
      return;
   end if;

   --  Header user data between 375 and Header_Size.
   if H.Header_Size > 375 then
      declare
         U : Byte_Buffer (0 .. 65_535) := [others => 0];
         N : constant Natural := Natural (H.Header_Size) - 375;
      begin
         if not Las_Spot.IO.Read_Raw_At (In_Path, 375, U (0 .. N - 1))
           or else not Las_Spot.IO.Write_Raw_At
             (Out_Path, 375, U (0 .. N - 1))
         then
            Fail ("cannot copy header user data");
            return;
         end if;
      end;
   end if;

   --  Copy non-LAZ VLRs in order.
   declare
      Out_At : Unsigned_64 := Unsigned_64 (H.Header_Size);
      Buf    : Byte_Buffer (0 .. 65_535) := [others => 0];
   begin
      if H.VLR_Count > 0 then
         for I in 0 .. Natural (H.VLR_Count) - 1 loop
            if not Las_Spot.IO.Read_Vlr_Header (In_Path, H, I, V) then
               Fail ("cannot read VLR");
               return;
            end if;
            if V.User_Id = Las_Spot.Validate.Laz_User_Id
              and then V.Record_Id = Las_Spot.Validate.Laz_Record_Id
            then
               null;
            else
               declare
                  VH : Byte_Buffer (0 .. 53) := [others => 0];
               begin
                  Las_Spot.Vlr.Serialize (V, VH);
                  if not Las_Spot.IO.Write_Raw_At (Out_Path, Out_At, VH) then
                     Fail ("cannot write VLR header");
                     return;
                  end if;
               end;
               declare
                  From : Unsigned_64 := 0;
                  Got  : Natural := 0;
               begin
                  while From < Unsigned_64 (V.Data_Length) loop
                     if not Las_Spot.IO.Read_Vlr_Data_Chunk
                       (In_Path, H, I, From, Buf, Got)
                     then
                        Fail ("cannot read VLR payload");
                        return;
                     end if;
                     exit when Got = 0;
                     if not Las_Spot.IO.Write_Raw_At
                       (Out_Path, Out_At + 54 + From, Buf (0 .. Got - 1))
                     then
                        Fail ("cannot write VLR payload");
                        return;
                     end if;
                     From := From + Unsigned_64 (Got);
                  end loop;
               end;
               Out_At := Out_At + 54 + Unsigned_64 (V.Data_Length);
            end if;
         end loop;
      end if;
      if Out_At /= Points_Off then
         Fail ("internal offset mismatch");
         return;
      end if;
   end;

   --  Stream points.
   declare
      R : constant Reader_Access := new Laz_Spot.Reader.Reader
        (Max_Chunk_Bytes => 2_000_000,
         Max_Chunk_Points => 50_000,
         Max_Table_Bytes => 1_000_000,
         Max_Point_Bytes => 15_550_000);
      Buf : Byte_Buffer (0 .. 1_048_575) := [others => 0];
      Got : Natural := 0;
      Written : Unsigned_64 := 0;
   begin
      Laz_Spot.Reader.Open (In_Path, R.all, Ok);
      if not Ok then
         Fail ("cannot open LAZ stream");
         return;
      end if;
      loop
         Laz_Spot.Reader.Next_Points (R.all, Buf, Got, Ok);
         exit when not Ok or else Got = 0;
         if not Las_Spot.IO.Write_Raw_At
           (Out_Path, Points_Off + Written,
            Buf (0 .. Got * Rec - 1))
         then
            Fail ("cannot write points");
            return;
         end if;
         Written := Written + Unsigned_64 (Got * Rec);
      end loop;
      if not Ok or else Written /= Total * Unsigned_64 (Rec) then
         Fail ("point stream failed");
         return;
      end if;
   end;

   --  Copy EVLRs and keep the WDP payload offset consistent.
   if H.EVLR_Count > 0 then
      Evlr_In := H.EVLR_Offset;
      Evlr_Out := New_H.EVLR_Offset;
      for I in 0 .. Natural (H.EVLR_Count) - 1 loop
         if not Las_Spot.IO.Read_Evlr_Header (In_Path, H, I, E) then
            Fail ("cannot read EVLR");
            return;
         end if;
         declare
            EH : Byte_Buffer (0 .. 59) := [others => 0];
         begin
            if not Las_Spot.IO.Read_Raw_At
              (In_Path, Evlr_In, EH)
              or else not Las_Spot.IO.Write_Raw_At
                (Out_Path, Evlr_Out, EH)
            then
               Fail ("cannot copy EVLR header");
               return;
            end if;
         end;
         Copy_Bytes (Evlr_In + 60, Evlr_Out + 60, E.Data_Length);
         if not Ok then
            Fail ("cannot copy EVLR payload");
            return;
         end if;
         Evlr_In := Evlr_In + 60 + E.Data_Length;
         Evlr_Out := Evlr_Out + 60 + E.Data_Length;
      end loop;
      if Evlr_Out /= Evlr_End then
         Fail ("internal EVLR offset mismatch");
         return;
      end if;
   end if;

   Put_Line ("decompressed " & Total'Image & " points to " & Out_Path);
end Laz_Decompress;
