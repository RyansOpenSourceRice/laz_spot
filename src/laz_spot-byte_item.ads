with Interfaces; use Interfaces;
with Las_Spot.Types; use Las_Spot.Types;
with Laz_Spot.Arithmetic; use Laz_Spot.Arithmetic;

   --  BYTE-item decode (LAZ 1.4 R1 clause 13.4, version 2): the extra
--  bytes of formats 0-5. Each of the n bytes has its own
--  256-symbol codec storing the mod-256 difference to the previous
--  item. The byte count is a discriminant without default, so the
--  context is always constrained (Byte_Context (Count => N)).
package Laz_Spot.Byte_Item
  with SPARK_Mode => On
is
   type Byte_Codecs is
     array (Natural range <>) of Symbol_Codec (Symbols => 256);

   type Byte_Context (Count : Natural) is record
      Codecs : Byte_Codecs (1 .. Count);
      Prev   : Byte_Buffer (1 .. Count);
   end record;

   --  (Re)start a context. First is the chunk's uncompressed lead
   --  item (1-based view of the n bytes).
   procedure Init_Context (C : out Byte_Context; First : Byte_Buffer)
     with Pre => C.Count > 0
       and then First'First = 1
       and then First'Length = C.Count;

    --  Next bytes from the stream. V is a 1-based view of n bytes.
    procedure Decode_Next
      (C : in out Byte_Context; S : in out Stream;
       Buf : Byte_Buffer; Pos : in out Natural;
       V : out Byte_Buffer; Ok : in out Boolean)
      with Pre => Buf'First = 0 and then Buf'Last < Natural'Last
        and then C.Count > 0
        and then V'First = 1
        and then V'Length = C.Count;

    --  One byte (index I, 1-based) from its own stream. Layered
    --  BYTE14 chunks (R1 Table 32, layers 14 .. 13 + n) give each
    --  extra byte its own layer; Decode_Next shares one stream.
    procedure Decode_Byte
      (C : in out Byte_Context; I : Natural; S : in out Stream;
       Buf : Byte_Buffer; Pos : in out Natural;
       V : out Unsigned_8; Ok : in out Boolean)
      with Pre => Buf'First = 0 and then Buf'Last < Natural'Last
        and then C.Count > 0
        and then I in 1 .. C.Count;

    --  Store n bytes, advancing the same state.
    procedure Encode_Next
      (C : in out Byte_Context; S : in out Stream;
       Buf : in out Byte_Buffer; Pos : in out Natural;
       V : Byte_Buffer; Ok : in out Boolean)
      with Pre => Buf'First = 0 and then Buf'Last < Natural'Last
        and then C.Count > 0
        and then V'First = 1
        and then V'Length = C.Count;

    --  One byte (index I, 1-based) to its own stream. Encode mirror
    --  of Decode_Byte for building layered test chunks.
    procedure Encode_Byte
      (C : in out Byte_Context; I : Natural; S : in out Stream;
       Buf : in out Byte_Buffer; Pos : in out Natural;
       V : Unsigned_8; Ok : in out Boolean)
      with Pre => Buf'First = 0 and then Buf'Last < Natural'Last
        and then C.Count > 0
        and then I in 1 .. C.Count;

end Laz_Spot.Byte_Item;
