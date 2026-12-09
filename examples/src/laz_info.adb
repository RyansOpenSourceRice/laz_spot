with Ada.Command_Line;
with Ada.Text_IO; use Ada.Text_IO;
with Laz_Spot.File_Info;
with Laz_Spot.Special_Vlr;

--  laz_info FILE.laz -- LAZ header and Special VLR summary.
procedure Laz_Info is
   I  : Laz_Spot.File_Info.Info;
   Ok : Boolean := True;
begin
   if Ada.Command_Line.Argument_Count /= 1 then
      Put_Line (Standard_Error, "usage: laz_info FILE.laz");
      Ada.Command_Line.Set_Exit_Status (2);
      return;
   end if;

   Laz_Spot.File_Info.Read (Ada.Command_Line.Argument (1), I, Ok);
   if not Ok then
      Put_Line (Standard_Error, "not a supported LAS 1.4 / LAZ file");
      Ada.Command_Line.Set_Exit_Status (2);
      return;
   end if;

   Put_Line ("file        : " & Ada.Command_Line.Argument (1));
   Put_Line ("version     : " & I.Header.Version_Major'Image & "."
             & I.Header.Version_Minor'Image);
   Put_Line ("format      : " & I.Header.Point_Format'Image
             & " (raw " & I.Raw_Format'Image & ")");
   Put_Line ("record len  : " & I.Header.Point_Rec_Length'Image);
   Put_Line ("points      : " & I.Header.Point_Count'Image);
   Put_Line ("compressed  : " & I.Compression_Flag'Image);
   Put_Line ("laz vlr     : " & I.Has_Laz_Vlr'Image
             & " index " & I.Laz_Vlr_Index'Image);
   if I.Has_Laz_Vlr then
      Put_Line ("compressor  : " & I.Params.Compressor'Image);
      Put_Line ("coder       : " & I.Params.Coder'Image);
      Put_Line ("chunk size  : " & I.Params.Chunk_Size'Image);
      Put_Line ("items       : " & I.Params.Num_Items'Image);
      for N in 0 .. Laz_Spot.File_Info.Item_Count (I) - 1 loop
         declare
            It : constant Laz_Spot.Special_Vlr.Item :=
              Laz_Spot.File_Info.Item (I, N);
         begin
            Put_Line ("  [" & N'Image & "] type " & It.Item_Type'Image
                      & " size " & It.Item_Size'Image
                      & " version " & It.Item_Version'Image);
         end;
      end loop;
   end if;
end Laz_Info;
