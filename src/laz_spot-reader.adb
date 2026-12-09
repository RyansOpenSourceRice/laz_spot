with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Las_Spot.IO;
with Laz_Spot.Special_Vlr;

package body Laz_Spot.Reader
  with SPARK_Mode => Off
is
   function U64 (N : Natural) return Unsigned_64 is
     (Unsigned_64 (N));

   procedure Reset (R : in out Reader) is
   begin
      R.Num_Chunks := 0;
      R.Table_Pos := 0;
      R.First_Chunk := 0;
      R.File_Size := 0;
      R.Total := 0;
      R.Done_Count := 0;
      R.Chunk_Index := 0;
      R.Chunk_Got := 0;
      R.Chunk_Used := 0;
      R.All_Done := False;
      R.Is_Raw := False;
      R.Raw_Offset := 0;
   end Reset;

   procedure Load_Next (R : in out Reader; Ok : in out Boolean)
   is
      Rec      : constant Natural := R.Config.Rec_Len;
      Count    : Unsigned_64 := 0;
      Bytes    : Unsigned_64 := 0;
      Offset   : Unsigned_64 := 0;
      Take     : Natural := 0;
      Need     : Natural := 0;
      Chunk    : Natural := 0;
      Got_C    : Unsigned_64 := 0;
      Header_P : constant Natural :=
        Natural (R.Info.Header.Offset_To_Points);
   begin
      if not Ok or else R.All_Done then
         return;
      end if;

      if R.Is_Raw then
         if R.Done_Count >= R.Total then
            R.All_Done := True;
            return;
         end if;
         declare
            Left : constant Unsigned_64 := R.Total - R.Done_Count;
         begin
            if Left < U64 (R.Max_Chunk_Points) then
               Take := Natural (Left);
            else
               Take := R.Max_Chunk_Points;
            end if;
         end;
         if Take = 0 then
            R.All_Done := True;
            return;
         end if;
         Need := Take * Rec;
         if Need > R.Max_Point_Bytes then
            Ok := False;
            return;
         end if;
         if not Las_Spot.IO.Read_Raw_At
           (To_String (R.Path), R.Raw_Offset,
            R.Chunk_Points (0 .. Need - 1))
         then
            Ok := False;
            return;
         end if;
         R.Raw_Offset := R.Raw_Offset + Unsigned_64 (Need);
         R.Chunk_Got := Take;
         R.Chunk_Used := 0;
         R.Done_Count := R.Done_Count + Unsigned_64 (Take);
         if R.Done_Count = R.Total then
            R.All_Done := True;
         end if;
         return;
      end if;

      if R.Chunk_Index >= R.Num_Chunks then
         if R.Done_Count /= R.Total then
            Ok := False;
         else
            R.All_Done := True;
         end if;
         return;
      end if;

      Chunk := R.Chunk_Index;
      if R.Config.Compressor = Laz_Spot.Special_Vlr.Pointwise then
         Count := R.Total;
         Offset := Unsigned_64 (Header_P);
         if R.File_Size < Offset then
            Ok := False;
            return;
         end if;
         Bytes := R.File_Size - Offset;
      else
         if R.Config.Adaptive and then R.Tabs (Chunk).Count > 0 then
            Count := Unsigned_64 (R.Tabs (Chunk).Count);
         elsif Chunk < R.Num_Chunks - 1 then
            Count := Unsigned_64 (R.Config.V_Chunk_Size);
         else
            Count := R.Total - R.Done_Count;
         end if;
         Bytes := Unsigned_64 (R.Tabs (Chunk).Bytes);
         Offset := Laz_Spot.Chunks.Chunk_Offset
           (R.First_Chunk, R.Tabs, Chunk);
      end if;

      if Count = 0
        or else Count > U64 (R.Max_Chunk_Points)
        or else Count > R.Total - R.Done_Count
        or else Bytes = 0
        or else Bytes > U64 (R.Max_Chunk_Bytes)
        or else Bytes > U64 (Natural'Last)
        or else Offset > Unsigned_64'Last - Bytes
        or else Offset + Bytes > R.File_Size
      then
         Ok := False;
         return;
      end if;

      if not Las_Spot.IO.Read_Raw_At
        (To_String (R.Path), Offset,
         R.Chunk_Bytes (0 .. Natural (Bytes) - 1))
      then
         Ok := False;
         return;
      end if;

      Laz_Spot.Assembly.Decode_Chunk
        (R.Info.Vlr (0 .. R.Info.Vlr_Len - 1), R.Config,
         R.Chunk_Bytes (0 .. Natural (Bytes) - 1), 0, Count,
         R.Chunk_Points, Got_C, Ok);
      if not Ok or else Got_C /= Count then
         Ok := False;
         return;
      end if;

      R.Chunk_Got := Natural (Count);
      R.Chunk_Used := 0;
      R.Done_Count := R.Done_Count + Count;
      R.Chunk_Index := R.Chunk_Index + 1;
      if R.Done_Count = R.Total then
         R.All_Done := True;
      end if;
   end Load_Next;

   procedure Open
     (Path : String; R : in out Reader; Ok : in out Boolean)
   is
      TP     : Unsigned_64 := 0;
      TB     : Byte_Buffer (0 .. 7) := [others => 0];
      Table_Len : Natural := 0;
      Points_At : Natural := 0;
      Compressor : Unsigned_16 := 0;
      Vlr_First : Natural := 0;
      Vlr_Last  : Natural := 0;
   begin
      Reset (R);
      R.Path := To_Unbounded_String (Path);
      Laz_Spot.File_Info.Read (Path, R.Info, Ok);
      if not Ok then
         return;
      end if;

      R.Total := Laz_Spot.File_Info.Point_Count (R.Info);
      Points_At := Natural (R.Info.Header.Offset_To_Points);
      Compressor := R.Info.Params.Compressor;
      if not Las_Spot.IO.File_Size (Path, R.File_Size) then
         Ok := False;
         return;
      end if;

      if R.Info.Has_Laz_Vlr then
         Vlr_First := 0;
         Vlr_Last := R.Info.Vlr_Len - 1;
      else
         Vlr_First := 0;
         Vlr_Last := 0;
      end if;

      Laz_Spot.Assembly.Build_Config
        (R.Info.Vlr (Vlr_First .. Vlr_Last),
         Natural (R.Info.Header.Point_Format),
         Natural (R.Info.Header.Point_Rec_Length),
         R.Info.Params.Chunk_Size, Compressor, R.Config, Ok);
      if not Ok then
         return;
      end if;

      R.Is_Raw := Compressor = Laz_Spot.Special_Vlr.No_Compression;
      R.Raw_Offset := Unsigned_64 (Points_At);
      R.All_Done := R.Total = 0;

      if R.Is_Raw then
         return;
      end if;

      if Compressor = Laz_Spot.Special_Vlr.Pointwise then
         R.Num_Chunks := 1;
         R.First_Chunk := Unsigned_64 (Points_At);
         if R.File_Size < Unsigned_64 (Points_At) then
            Ok := False;
            return;
         end if;
         return;
      end if;

      --  Chunked (2) or layered chunked (3): table position is
      --  the 8-byte field at the point-data offset.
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
      TP := Get_U64 (TB, 0);
      if TP > Unsigned_64 (Natural'Last) then
         Ok := False;
         return;
      end if;
      R.Table_Pos := Natural (TP);
      if Unsigned_64 (R.Table_Pos) > R.File_Size then
         Ok := False;
         return;
      end if;
      declare
         Len : constant Unsigned_64 :=
           R.File_Size - Unsigned_64 (R.Table_Pos);
      begin
         if Len > U64 (R.Max_Table_Bytes) then
            Ok := False;
            return;
         end if;
         Table_Len := Natural (Len);
      end;

      if Table_Len < 8 then
         Ok := False;
         return;
      end if;
      if not Las_Spot.IO.Read_Raw_At
        (Path, TP, R.Table_Buf (0 .. Table_Len - 1))
      then
         Ok := False;
         return;
      end if;
      Laz_Spot.Chunks.Decode_Chunk_Table
        (R.Table_Buf (0 .. Table_Len - 1), 0, R.Config.Adaptive,
         R.Tabs, R.Num_Chunks, Ok);
      if not Ok then
         return;
      end if;
      if R.Num_Chunks > Max_Chunks then
         Ok := False;
         return;
      end if;
      if R.Total = 0 then
         if R.Num_Chunks /= 0 then
            Ok := False;
         else
            R.All_Done := True;
         end if;
         return;
      end if;
      if R.Num_Chunks = 0 then
         Ok := False;
         return;
      end if;
      R.First_Chunk := Laz_Spot.Chunks.First_Chunk_Offset
        (Unsigned_64 (Points_At), True);
   end Open;

   procedure Next_Points
     (R : in out Reader; Buf : in out Byte_Buffer;
      Got : out Natural; Ok : in out Boolean)
   is
      Rec : constant Natural := R.Config.Rec_Len;
      Cap : Natural := 0;
      Take : Natural := 0;
      Avail : Natural := 0;
   begin
      Got := 0;
      if not Ok then
         return;
      end if;
      if Rec = 0 then
         Ok := False;
         return;
      end if;
      Cap := Buf'Length / Rec;
      if Cap = 0 then
         if not Done (R) then
            Ok := False;
         end if;
         return;
      end if;

      while Got < Cap loop
         if R.Chunk_Used >= R.Chunk_Got then
            if R.All_Done then
               exit;
            end if;
            Load_Next (R, Ok);
            if not Ok then
               return;
            end if;
            if R.All_Done and then R.Chunk_Used >= R.Chunk_Got then
               exit;
            end if;
         end if;
         Avail := R.Chunk_Got - R.Chunk_Used;
         Take := Natural'Min (Avail, Cap - Got);
         if Take = 0 then
            exit;
         end if;
         Buf (Got * Rec .. (Got + Take) * Rec - 1) :=
           R.Chunk_Points
             (R.Chunk_Used * Rec .. (R.Chunk_Used + Take) * Rec - 1);
         Got := Got + Take;
         R.Chunk_Used := R.Chunk_Used + Take;
      end loop;
   end Next_Points;

   function Done (R : Reader) return Boolean is
     (R.All_Done and then R.Chunk_Used >= R.Chunk_Got);

   function Total_Points (R : Reader) return Unsigned_64 is
     (R.Total);

   function Points_Remaining (R : Reader) return Unsigned_64 is
     (R.Total - R.Done_Count
      + Unsigned_64 (R.Chunk_Got - R.Chunk_Used));

end Laz_Spot.Reader;
