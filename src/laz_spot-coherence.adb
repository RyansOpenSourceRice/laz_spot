with Interfaces; use Interfaces;
with Las_Spot.Types; use Las_Spot.Types;
with Las_Spot.IO;
with Laz_Spot.Assembly;
with Laz_Spot.Chunks;
with Laz_Spot.File_Info;
with Laz_Spot.Framing;
with Laz_Spot.Special_Vlr;

package body Laz_Spot.Coherence
  with SPARK_Mode => Off
is
   Max_Chunks      : constant := 4_096;
   Max_Table_Bytes : constant := 1_000_000;
   Max_Chunk_Bytes : constant := 2_000_000;

   procedure Check
     (Path : String; R : out Report; Ok : in out Boolean)
   is
      I        : Laz_Spot.File_Info.Info;
      Format   : Natural := 0;
      Rec      : Natural := 0;
      Comp     : Unsigned_16 := 0;
      Total    : Unsigned_64 := 0;
      File_Len : Unsigned_64 := 0;
      Points_At : Natural := 0;
      Adaptive : Boolean := False;

      TB       : Byte_Buffer (0 .. 7) := [others => 0];
      Table_Pos : Unsigned_64 := 0;
      Tabs     : Laz_Spot.Chunks.Chunk_Array (0 .. Max_Chunks - 1);
      Num      : Natural := 0;
      First    : Unsigned_64 := 0;
      Tbl_Ok   : Boolean := True;
      Done     : Unsigned_64 := 0;
      Count    : Unsigned_64 := 0;
      Count_Ok : Boolean := True;
      Sizes_Ok : Boolean := True;
      Layers_Ok : Boolean := True;

      Table_Buf : Byte_Buffer (0 .. Max_Table_Bytes) := [others => 0];
      Chunk_Buf : Byte_Buffer (0 .. Max_Chunk_Bytes) := [others => 0];
   begin
      R := Unchecked;

      Laz_Spot.File_Info.Read (Path, I, Ok);
      if not Ok then
         return;
      end if;
      R.Header_Ok := True;
      R.Vlr_Ok := True;

      Format := Natural (I.Header.Point_Format);
      Rec := Natural (I.Header.Point_Rec_Length);
      Comp := I.Params.Compressor;
      Total := Laz_Spot.File_Info.Point_Count (I);
      if not Las_Spot.IO.File_Size (Path, File_Len) then
         Ok := False;
         return;
      end if;

      R.Vlr_Ok := I.Has_Laz_Vlr or else Comp = Laz_Spot.Special_Vlr.No_Compression;
      R.Compressor_Ok := Laz_Spot.Special_Vlr.Compressor_Valid_For_Format
        (Comp, Unsigned_8 (Format));
      Adaptive := I.Params.Chunk_Size = Laz_Spot.Special_Vlr.Adaptive_Zero
        or else I.Params.Chunk_Size = Laz_Spot.Special_Vlr.Adaptive_Max;
      R.Chunking_Ok := Comp = Laz_Spot.Special_Vlr.No_Compression
        or else Laz_Spot.Special_Vlr.Chunking_Valid_For_Format
          (I.Params.Chunk_Size, Unsigned_8 (Format));

      if Comp = Laz_Spot.Special_Vlr.No_Compression then
         R.Table_Ok := True;
         R.Sizes_Ok := True;
         R.Counts_Ok := True;
         R.Layers_Ok := True;
         return;
      end if;

      Points_At := Natural (I.Header.Offset_To_Points);

      if Comp = Laz_Spot.Special_Vlr.Pointwise then
         R.Table_Ok := True;
         R.Sizes_Ok := Unsigned_64 (Points_At) <= File_Len;
         R.Counts_Ok := (Total = 0)
           or else (Unsigned_64 (Points_At) < File_Len);
         R.Layers_Ok := True;
         return;
      end if;

      --  Chunked (2) or layered chunked (3).
      if Points_At > Natural'Last - 8 then
         Ok := False;
         return;
      end if;
      if not Las_Spot.IO.Read_Raw_At
        (Path, Unsigned_64 (Points_At), TB)
      then
         Ok := False;
         return;
      end if;
      Table_Pos := Get_U64 (TB, 0);
      if Table_Pos > File_Len then
         R.Table_Ok := False;
         return;
      end if;
      declare
         Len : constant Unsigned_64 := File_Len - Table_Pos;
      begin
         if Len < 8 or else Len > Unsigned_64 (Max_Table_Bytes) then
            R.Table_Ok := False;
            return;
         end if;
         if not Las_Spot.IO.Read_Raw_At
           (Path, Table_Pos, Table_Buf (0 .. Natural (Len) - 1))
         then
            Ok := False;
            return;
         end if;
         Laz_Spot.Chunks.Decode_Chunk_Table
           (Table_Buf (0 .. Natural (Len) - 1), 0, Adaptive,
            Tabs, Num, Tbl_Ok);
         R.Table_Ok := Tbl_Ok
           and then Num <= Max_Chunks
           and then (Num > 0 or else Total = 0);
      end;
      if not R.Table_Ok then
         return;
      end if;

      First := Laz_Spot.Chunks.First_Chunk_Offset
        (Unsigned_64 (Points_At), True);

      for K in 0 .. Num - 1 loop
         declare
            Off : constant Unsigned_64 :=
              Laz_Spot.Chunks.Chunk_Offset (First, Tabs, K);
            Bytes : constant Unsigned_64 :=
              Unsigned_64 (Tabs (K).Bytes);
         begin
            if Tabs (K).Bytes = 0
              or else Off > File_Len
              or else Bytes > File_Len - Off
            then
               Sizes_Ok := False;
            end if;

            if Adaptive and then Tabs (K).Count > 0 then
               Count := Unsigned_64 (Tabs (K).Count);
            elsif K < Num - 1 then
               Count := Unsigned_64 (I.Params.Chunk_Size);
            else
               Count := Total - Done;
            end if;
            if Count = 0 or else Count > Total - Done then
               Count_Ok := False;
            else
               Done := Done + Count;
            end if;

            if Format >= 6 and then Tabs (K).Bytes > 0 then
               if Bytes > Unsigned_64 (Max_Chunk_Bytes) then
                  Layers_Ok := False;
               end if;
               if not Las_Spot.IO.Read_Raw_At
                 (Path, Off, Chunk_Buf (0 .. Natural (Bytes) - 1))
               then
                  Ok := False;
                  return;
               end if;
               declare
                  Sizes : Laz_Spot.Framing.Layer_Array
                    (0 .. Laz_Spot.Assembly.Max_Layers - 1) :=
                    [others => 0];
                  Num_L : Natural := 0;
                  Chunk_Size : Unsigned_32 := 0;
                  Data_Start : Natural := 0;
                  Lyr_Ok : Boolean := True;
                  Sum : Unsigned_64 := 0;
               begin
                  Laz_Spot.Framing.Decode_Layer_Table
                    (I.Vlr (0 .. I.Vlr_Len - 1),
                     Chunk_Buf (0 .. Natural (Bytes) - 1), Rec,
                     Sizes, Num_L, Chunk_Size, Data_Start, Lyr_Ok);
                  if not Lyr_Ok
                    or else Num_L /= Laz_Spot.Framing.Layer_Entry_Count
                      (I.Vlr (0 .. I.Vlr_Len - 1))
                    or else Unsigned_64 (Chunk_Size) /= Count
                  then
                     Layers_Ok := False;
                  else
                     for L in 1 .. Num_L - 1 loop
                        Sum := Sum + Unsigned_64 (Sizes (L));
                     end loop;
                     if Unsigned_64 (Data_Start) + Sum > Bytes then
                        Layers_Ok := False;
                     end if;
                  end if;
               end;
            end if;
         end;
      end loop;

      if Done /= Total then
         Count_Ok := False;
      end if;
      R.Sizes_Ok := Sizes_Ok;
      R.Counts_Ok := Count_Ok;
      R.Layers_Ok := Layers_Ok;
   end Check;

end Laz_Spot.Coherence;
