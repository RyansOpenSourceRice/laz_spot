with Interfaces; use Interfaces;
with Las_Spot.Types; use Las_Spot.Types;

--  Chunk-to-point assembly (LAZ 1.4 R1 clauses 11-12): turn the
--  compressed point block into flat LAS point records.
--
--  The caller owns all file geometry: Vlr is the 0-based LAZ
--  Special VLR item list, File the 0-based image holding the
--  point block at Points_At, Table_Pos the absolute chunk-table
--  position (ignored unless chunked), Total the header point
--  count, Format the PDRF (0 .. 10), Rec_Len the record length,
--  V_Chunk_Size the VLR chunk size, and Compressor the Table 9
--  code. Points receives Total flat records back to back.
--
--  Documented limits: at most Max_Chunks chunks, Max_Layers
--  layer-table entries, Max_Extra extra bytes per record, and
--  Max_Chunk_Payload layer bytes per chunk. Anything bigger
--  reports Ok = False. The 50_000-point reference chunks are far
--  below the payload cap; lifting it is streaming-API work.
--
--  Assumption under E2E test: Chunk size counts the lead record,
--  so a chunk holds 1 uncompressed + (size - 1) compressed
--  points. The first VLR item must be the point item
--  (Point10 for 0-5, Point14 for 6-10); extras follow in VLR
--  order, which the encoder is required to keep in Table 32
--  order.
package Laz_Spot.Assembly
  with SPARK_Mode => On
is
   Max_Chunks : constant := 4096;
   Max_Layers : constant := 257;
   Max_Extra  : constant := 244;
   Max_Chunk_Payload : constant := 2_000_000;

     Base_Rec_Len : constant array (0 .. 10) of Natural :=
      [20, 20, 20, 20, 20, 20, 30, 30, 30, 30, 30];
   --  Point-item base only: Point10 is 20 bytes (formats 0-5),
   --  Point14 is 30 bytes (formats 6-10). Extras accumulate in
   --  EB during validation, so the check is Base + EB = Rec_Len.

   Max_Rec : constant := 67 + Max_Extra;

   --  Validated item layout for one chunk.  Format is the logical
   --  PDRF (compression bits already removed); Rec_Len is the full
   --  uncompressed record length including extras.
   type Chunk_Config is record
      Format      : Natural := 0;
      Rec_Len     : Natural := 0;
      N_Items     : Natural := 0;
      Has_Gps     : Boolean := False;
      Has_Rgb     : Boolean := False;
      Has_Wave    : Boolean := False;
      Has_Rgb14   : Boolean := False;
      Has_Nir     : Boolean := False;
      Has_Wave14  : Boolean := False;
      Byte_N      : Natural := 0;
      Byte_Off    : Natural := 0;
      For_14      : Boolean := False;
      Chunked     : Boolean := False;
      Adaptive    : Boolean := False;
      V_Chunk_Size : Unsigned_32 := 0;
      Compressor  : Unsigned_16 := 0;
   end record;

   --  Validate the VLR item list against Format/Rec_Len/Compressor
   --  and map the extras.  Compressor 0 (raw LAS) returns a minimal
   --  config without requiring a LAZ VLR.
   procedure Build_Config
     (Vlr : Byte_Buffer; Format : Natural; Rec_Len : Natural;
      V_Chunk_Size : Unsigned_32; Compressor : Unsigned_16;
      Config : out Chunk_Config; Ok : in out Boolean)
     with Pre => Vlr'First = 0
       and then Vlr'Last < Natural'Last
       and then Format <= 10
       and then Rec_Len > 0
       and then Rec_Len <= Max_Rec;

   --  Decode one chunk image into flat records.  File starts at the
   --  chunk's first record (FPos 0 for a caller-owned chunk buffer).
   --  Count includes the uncompressed lead record.
   procedure Decode_Chunk
     (Vlr : Byte_Buffer; Config : Chunk_Config; File : Byte_Buffer;
      FPos : Natural; Count : Unsigned_64;
      Points : out Byte_Buffer; Got : out Unsigned_64;
      Ok : in out Boolean)
     with Pre => Vlr'First = 0
       and then Vlr'Last < Natural'Last
       and then File'First = 0
       and then File'Last < Natural'Last
       and then Points'First = 0
       and then Count > 0;

   --  Flat LAS records for the whole point block.
   procedure Decode_Points
     (Vlr : Byte_Buffer; File : Byte_Buffer;
      Points_At : Natural; Table_Pos : Natural;
      Total : Unsigned_64; Format : Natural; Rec_Len : Natural;
      V_Chunk_Size : Unsigned_32; Compressor : Unsigned_16;
      Points : out Byte_Buffer; Got : out Unsigned_64;
      Ok : in out Boolean)
      with Pre => Vlr'First = 0
        and then Vlr'Last < Natural'Last
        and then File'First = 0
        and then File'Last < Natural'Last
        and then Points'First = 0
        and then Format <= 10
        and then Rec_Len > 0
        and then Rec_Len <= Max_Rec;

end Laz_Spot.Assembly;
