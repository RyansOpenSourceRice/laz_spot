with Ada.Strings.Unbounded;
with Interfaces; use Interfaces;
with Las_Spot.Types; use Las_Spot.Types;
with Laz_Spot.Assembly;
with Laz_Spot.Chunks;
with Laz_Spot.File_Info;

--  Streaming LAZ point decoder over Las_Spot.IO geometry.
--
--  A Reader opens a LAS 1.4 / LAZ file, validates the LAZ Special
--  VLR, decodes the chunk table, and then serves uncompressed point
--  records in caller-sized batches.  Only one compressed chunk is
--  held at a time; the whole file is never loaded.
--
--  Capacity is caller-sized through discriminants:
--    Max_Chunk_Bytes  largest compressed chunk accepted
--    Max_Chunk_Points largest point count in one chunk
--    Max_Table_Bytes  largest encoded chunk table accepted
--
--  Compressor 1 (pointwise) is a single chunk in the wire format,
--  so it needs Max_Chunk_Bytes and Max_Chunk_Points large enough
--  for the whole point block.  Compressors 2 and 3 stream chunk by
--  chunk.  Compressor 0 is raw LAS and is read in batches directly.
package Laz_Spot.Reader
  with SPARK_Mode => Off
is
   Max_Chunks : constant := 4_096;

   type Reader
     (Max_Chunk_Bytes  : Natural := 2_000_000;
      Max_Chunk_Points : Natural := 50_000;
      Max_Table_Bytes  : Natural := 262_144;
      Max_Point_Bytes  : Natural := 15_550_000)
   is limited private;

   --  Open and validate the file.  Ok is False for unsupported
   --  headers, malformed LAZ parameters, or a chunk table that
   --  exceeds Max_Table_Bytes / Max_Chunks.
   procedure Open
     (Path : String; R : in out Reader; Ok : in out Boolean)
     with Pre => R.Max_Chunk_Bytes > 0
       and then R.Max_Chunk_Points > 0
       and then R.Max_Table_Bytes >= 8
       and then R.Max_Point_Bytes > 0;

   --  Copy as many whole point records as fit in Buf.  Buf must be
   --  at least one record long unless the stream is already done.
   --  Got = 0 with Ok = True means clean end of stream.
   procedure Next_Points
     (R : in out Reader; Buf : in out Byte_Buffer;
      Got : out Natural; Ok : in out Boolean)
     with Pre => Buf'First = 0;

   function Done (R : Reader) return Boolean;

   function Total_Points (R : Reader) return Unsigned_64;

   function Points_Remaining (R : Reader) return Unsigned_64;

private
   type Reader
     (Max_Chunk_Bytes  : Natural := 2_000_000;
      Max_Chunk_Points : Natural := 50_000;
      Max_Table_Bytes  : Natural := 262_144;
      Max_Point_Bytes  : Natural := 15_550_000)
   is limited record
      Path          : Ada.Strings.Unbounded.Unbounded_String;
      Info          : Laz_Spot.File_Info.Info;
      Config        : Laz_Spot.Assembly.Chunk_Config;
      Tabs          : Laz_Spot.Chunks.Chunk_Array (0 .. Max_Chunks - 1);
      Num_Chunks    : Natural := 0;
      Table_Pos     : Natural := 0;
      First_Chunk   : Unsigned_64 := 0;
      File_Size     : Unsigned_64 := 0;
      Total         : Unsigned_64 := 0;
      Done_Count    : Unsigned_64 := 0;
      Chunk_Index   : Natural := 0;
      Chunk_Got     : Natural := 0;
      Chunk_Used    : Natural := 0;
      All_Done      : Boolean := False;
      Is_Raw        : Boolean := False;
      Raw_Offset    : Unsigned_64 := 0;
      Table_Buf     : Byte_Buffer (0 .. Max_Table_Bytes) :=
        [others => 0];
      Chunk_Bytes   : Byte_Buffer (0 .. Max_Chunk_Bytes) :=
        [others => 0];
      Chunk_Points  : Byte_Buffer (0 .. Max_Point_Bytes) :=
        [others => 0];
   end record;
end Laz_Spot.Reader;
