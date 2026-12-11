with Interfaces; use Interfaces;
with Las_Spot.Types; use Las_Spot.Types;

--  Chunk table decode (LAZ 1.4 R1 clauses 11.5-11.6) plus chunk
--  offset math and the pointwise single-chunk path (11.2).
--
--  The table stores a raw 8-byte header (version, number of chunks)
--  followed by one 32-bit integer compressor with 2 instances:
--  instance 1 carries the per-chunk point counts (adaptive chunking
--  only), instance 2 the per-chunk byte sizes. Both instances share
--  one corrector bank. Chunk payloads (first records, layer tables,
--  item streams) are the next slice; this package stops at framing.
package Laz_Spot.Chunks
  with SPARK_Mode => On
is
   Chunk_Table_Version : constant Unsigned_32 := 0;

   type Chunk_Entry is record
      --  Points in the chunk. Zero when not stored (non-adaptive
      --  layouts); the caller then uses the global chunk size.
      Count : Unsigned_32 := 0;
      --  Compressed chunk payload bytes (excludes the 8-byte
      --  table-position field and the table itself).
      Bytes : Unsigned_32 := 0;
   end record;

   type Chunk_Array is array (Natural range <>) of Chunk_Entry;

   --  Decode one chunk table. Buf holds the table bytes starting at
   --  Table_Pos (usually 0); file offsets are computed separately.
   --  Chunks must hold Num entries; Num returns the table count.
   --  Version must be 0, adaptive counts must exceed 0, byte sizes
   --  must be non-negative; anything else (or short input) gives
   --  Ok = False, never a raise.
   procedure Decode_Chunk_Table
     (Buf : Byte_Buffer; Table_Pos : Natural;
      Adaptive : Boolean;
      Chunks : out Chunk_Array; Num : out Natural; Ok : in out Boolean)
     with Pre => Buf'First = 0 and then Buf'Last < Natural'Last and then Chunks'First = 0,
          Post => (if Ok and then Num > 0 then Num - 1 <= Chunks'Last);

   --  File offset of the first chunk: right after the 8-byte
   --  table-position field for chunked layouts, at the point-data
   --  offset itself for pointwise (compressor 1, R1 11.2).
   function First_Chunk_Offset
     (Point_Data_Offset : Unsigned_64; Chunked : Boolean)
      return Unsigned_64;

   --  File offset of chunk Index (0-based) within the decoded
   --  prefix: First plus the byte sizes of all earlier chunks
   --  (R1 11.6 NOTE). Pass the decoded slice (entries 0 .. Num - 1).
   function Chunk_Offset
     (First : Unsigned_64; Chunks : Chunk_Array; Index : Natural)
      return Unsigned_64
     with Pre => Chunks'First = 0 and then Index <= Chunks'Last;

end Laz_Spot.Chunks;
