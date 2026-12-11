with Las_Spot.Types; use Las_Spot.Types;
with Laz_Spot.Arithmetic; use Laz_Spot.Arithmetic;
with Laz_Spot.Byte_Item; use Laz_Spot.Byte_Item;

--  BYTE14-item decode (LAZ 1.4 R1 clause 14.4, version 3): the
--  per-byte differences of Byte_Item under four scanner-channel
--  contexts (R1 12.2), one layer per byte. The context follows the
--  previously processed Point14 item, with the same copy/quirk
--  switch rules as RGB14. Encode_Next mirrors the state machine
--  for tests.
package Laz_Spot.Byte14
  with SPARK_Mode => On
is
   type Ctx_Set (Count : Natural) is record
      C0, C1, C2, C3 : Byte_Context (Count => Count);
   end record;

   type Used_Flags is array (0 .. 3) of Boolean;

   type Byte14_Context (Count : Natural) is record
      Ctx   : Ctx_Set (Count);
      Used  : Used_Flags := [others => False];
      Cur   : Natural range 0 .. 3 := 0;
      First : Byte_Buffer (1 .. Count);
   end record;

    --  (Re)start with the chunk's uncompressed lead bytes
    --  (1-based view of n bytes). Lead_Ctx is the lead Point14
    --  scanner channel; that context starts used.
    procedure Init_Context
      (C : out Byte14_Context; First : Byte_Buffer;
       Lead_Ctx : Natural := 0)
      with Pre => First'First = 1
        and then First'Length = C.Count
        and then C.Count > 0
        and then Lead_Ctx <= 3;

   --  Next bytes under point context Pt_Ctx (0..3); V is a
   --  1-based view of n bytes.
   procedure Decode_Next
     (C : in out Byte14_Context; Pt_Ctx : Natural; S : in out Stream;
      Buf : Byte_Buffer; Pos : in out Natural;
      V : out Byte_Buffer; Ok : in out Boolean)
     with Pre => Buf'First = 0
       and then Buf'Last < Natural'Last
       and then C.Count > 0
       and then Pt_Ctx <= 3
       and then V'First = 1
       and then V'Length = C.Count;

    --  Store n bytes under point context Pt_Ctx (0..3).
    procedure Encode_Next
      (C : in out Byte14_Context; Pt_Ctx : Natural; S : in out Stream;
       Buf : in out Byte_Buffer; Pos : in out Natural;
       V : Byte_Buffer; Ok : in out Boolean)
      with Pre => Buf'First = 0
        and then Buf'Last < Natural'Last
        and then C.Count > 0
        and then Pt_Ctx <= 3
        and then V'First = 1
        and then V'Length = C.Count;

    --  Layered vectors: one stream and cursor per extra byte.
    --  Ss and Ps are 1-based with one entry per byte. Bufs is a
    --  0-based image (typically the whole chunk or file); Offs (I)
    --  is byte I's absolute start inside Bufs, ascending, so byte
    --  I's length is the gap to the next start (or to Bufs'Length
    --  for the last byte). A zero-length layer carries no data:
    --  that byte keeps the chunk lead value.
    type Stream_Vec is array (Positive range <>) of Stream;
    type Position_Vec is array (Positive range <>) of Natural;
    type Offset_Vec is array (Positive range <>) of Natural;

    --  Next bytes under Pt_Ctx, each byte from its own layer
    --  (real chunk layout, R1 Table 32 layers 14 .. 13 + n).
    procedure Decode_Layered
      (C : in out Byte14_Context; Pt_Ctx : Natural;
       Ss : in out Stream_Vec; Bufs : Byte_Buffer; Offs : Offset_Vec;
       Ps : in out Position_Vec; V : out Byte_Buffer; Ok : in out Boolean)
      with Pre => Pt_Ctx <= 3
        and then C.Count > 0
        and then Ss'First = 1
        and then Ss'Length = C.Count
        and then Ps'First = 1
        and then Ps'Length = C.Count
        and then Offs'First = 1
        and then Offs'Length = C.Count
        and then Bufs'First = 0
        and then Bufs'Last < Natural'Last
        and then V'First = 1
        and then V'Length = C.Count;

    --  Store bytes under Pt_Ctx, each byte to its own stream.
    --  Encode mirror of Decode_Layered for building test chunks.
    --  Every byte is emitted (Offs only locates the writes); the
    --  harness skips bytes whose layers must stay empty.
    procedure Encode_Layered
      (C : in out Byte14_Context; Pt_Ctx : Natural;
       Ss : in out Stream_Vec; Bufs : in out Byte_Buffer;
       Offs : Offset_Vec; Ps : in out Position_Vec;
       V : Byte_Buffer; Ok : in out Boolean)
      with Pre => Pt_Ctx <= 3
        and then C.Count > 0
        and then Ss'First = 1
        and then Ss'Length = C.Count
        and then Ps'First = 1
        and then Ps'Length = C.Count
        and then Offs'First = 1
        and then Offs'Length = C.Count
        and then Bufs'First = 0
        and then Bufs'Last < Natural'Last
        and then V'First = 1
        and then V'Length = C.Count;

end Laz_Spot.Byte14;
