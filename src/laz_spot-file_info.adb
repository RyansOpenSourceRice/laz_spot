with Las_Spot.Header;
with Las_Spot.IO;
with Las_Spot.Validate;
with Las_Spot.Vlr;
with Laz_Spot.Special_Vlr; use Laz_Spot.Special_Vlr;

package body Laz_Spot.File_Info
  with SPARK_Mode => Off
is
   Header_Length : constant := Las_Spot.Header.Header_Length;

   procedure Read
     (Path : String; I : out Info; Ok : in out Boolean)
   is
      Raw_H : Las_Spot.Header.Public_Header;
      H     : Las_Spot.Header.Public_Header;
      HB    : Byte_Buffer (0 .. Header_Length - 1) := [others => 0];
      V     : Las_Spot.Vlr.Vlr_Header;
      Idx   : Natural := 0;
      Found : Boolean := False;
      Logical_Format : Natural := 0;
      Compressor : Unsigned_16 := 0;
   begin
      I.Raw_Format := 0;
      I.Compression_Flag := False;
      I.Has_Laz_Vlr := False;
      I.Laz_Vlr_Index := 0;
      I.Params := (Compressor => 0, Coder => 0,
                   Version_Major => 0, Version_Minor => 0,
                   Version_Revision => 0, Options => 0,
                   Chunk_Size => 0, Num_Items => 0);
      I.Vlr := [others => 0];
      I.Vlr_Len := 0;

      if not Ok then
         return;
      end if;

      if not Las_Spot.IO.Read_Raw_At (Path, 0, HB) then
         Ok := False;
         return;
      end if;
      if not Las_Spot.Header.Valid_Signature (HB) then
         Ok := False;
         return;
      end if;

      Raw_H := Las_Spot.Header.Parse (HB);
      I.Raw_Format := Raw_H.Point_Format;
      I.Compression_Flag :=
        (Raw_H.Point_Format and 16#C0#) /= 0;

      --  LAZ stores the logical PDRF with compression bits 6-7 set.
      --  Mask both so a future las_spot change is harmless here.
      H := Raw_H;
      H.Point_Format := Raw_H.Point_Format and 16#3F#;
      Logical_Format := Natural (H.Point_Format);

      if H.Version_Major /= 1
        or else H.Version_Minor /= 4
        or else H.Header_Size < Header_Length
        or else Logical_Format > 10
        or else H.Point_Rec_Length = 0
        or else not Las_Spot.Header.Is_Supported (H)
      then
         Ok := False;
         return;
      end if;

      I.Header := H;

      --  Walk the VLR chain.  Read_Vlr_Header only needs the header
      --  geometry, so the unmodified raw header works here.
      if Raw_H.VLR_Count > 0 then
         for N in 0 .. Natural (Raw_H.VLR_Count) - 1 loop
            if not Las_Spot.IO.Read_Vlr_Header (Path, Raw_H, N, V) then
               Ok := False;
               return;
            end if;
            if V.User_Id = Las_Spot.Validate.Laz_User_Id
              and then V.Record_Id = Las_Spot.Validate.Laz_Record_Id
            then
               if Found then
                  Ok := False;
                  return;
               end if;
               Found := True;
               Idx := N;
               exit;
            end if;
         end loop;
      end if;

      if not Found then
         --  Plain LAS 1.4 (compressor 0).  A compression marker
         --  without the LAZ VLR is incoherent.
         if I.Compression_Flag then
            Ok := False;
            return;
         end if;
         I.Params.Compressor := No_Compression;
         return;
      end if;

      I.Has_Laz_Vlr := True;
      I.Laz_Vlr_Index := Idx;
      if not Las_Spot.IO.Read_Vlr_Header (Path, Raw_H, Idx, V) then
         Ok := False;
         return;
      end if;
      I.Vlr_Len := Natural (V.Data_Length);
      if I.Vlr_Len > Max_Vlr_Payload then
         Ok := False;
         return;
      end if;
      if not Las_Spot.IO.Read_Vlr_Data (Path, Raw_H, Idx, I.Vlr) then
         Ok := False;
         return;
      end if;
      if not Payload_Complete (I.Vlr_Len) then
         Ok := False;
         return;
      end if;

      I.Params := Parse_Params (I.Vlr (0 .. I.Vlr_Len - 1));
      Compressor := I.Params.Compressor;

      if not Coder_Is_Arithmetic (I.Params)
        or else Has_Compat_Mode (I.Params)
        or else not Compressor_Valid_For_Format
          (Compressor, H.Point_Format)
        or else not Chunking_Valid_For_Format
          (I.Params.Chunk_Size, H.Point_Format)
        or else not Valid_Combination
          (I.Vlr (0 .. I.Vlr_Len - 1), H.Point_Format, Compressor)
        or else Described_Length (I.Vlr (0 .. I.Vlr_Len - 1))
          /= Natural (H.Point_Rec_Length)
        or else not I.Compression_Flag
      then
         Ok := False;
         return;
      end if;
   end Read;

   function Item_Count (I : Info) return Natural is
     (if I.Has_Laz_Vlr then
         Special_Vlr.Item_Count (I.Vlr_Len)
      else
         0);

   function Item (I : Info; Index : Natural)
     return Special_Vlr.Item
   is
   begin
      return Get_Item (I.Vlr (0 .. I.Vlr_Len - 1), Index);
   end Item;

end Laz_Spot.File_Info;
