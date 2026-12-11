with Interfaces; use Interfaces;
with Las_Spot.Types; use Las_Spot.Types;
with Las_Spot.Wave_Packet; use Las_Spot.Wave_Packet;
with Laz_Spot.Arithmetic; use Laz_Spot.Arithmetic;
with Laz_Spot.Integers; use Laz_Spot.Integers;

--  Wavepacket13-item decode (LAZ 1.4 R1 clause 13.5, version 1):
--  the waveform descriptor of formats 4 and 5. The descriptor
--  index rides a plain symbol codec; the 64-bit data offset uses a
--  2-bit type (same / append-previous-size / small-diff /
--  full-store) with the small diff chained off the last type-2
--  diff; packet size, return location and the three parametric
--  fields are integer-compressed on their bit patterns (floats
--  treated as signed 32-bit). Encode_Next mirrors the offset-type
--  choice for synthetic round-trips.
package Laz_Spot.Wave13
  with SPARK_Mode => On
is
   subtype Odt_Range is Natural range 0 .. 3;

   type Odt_Codecs is array (Odt_Range) of Symbol_Codec (Symbols => 4);
   type Pd_Instances is array (0 .. 2) of Integer_Instance;

   type Wave13_Context is record
      Desc      : Symbol_Codec (Symbols => 256);
      Odt       : Odt_Codecs;
      Off_Bank  : Corrector_Bank;
      Off_I     : Integer_Instance;
      Size_Bank : Corrector_Bank;
      Size_I    : Integer_Instance;
      Ret_Bank  : Corrector_Bank;
      Ret_I     : Integer_Instance;
      Pd_Bank   : Corrector_Bank;
      Pd_I      : Pd_Instances;
      Prev      : Packet;
      Prev_Odt  : Odt_Range := 0;
      Last_Diff : Integer_32 := 0;
   end record;

   --  (Re)start a context. First is the chunk's uncompressed lead
   --  item (its offset-diff type counts as 0 for instance choice).
   procedure Init_Context (C : out Wave13_Context; First : Packet);

   --  Next wave packet from the stream (Table 47 order).
   procedure Decode_Next
     (C : in out Wave13_Context; S : in out Stream;
      Buf : Byte_Buffer; Pos : in out Natural;
      P : out Packet; Ok : in out Boolean)
     with Pre => Buf'First = 0 and then Buf'Last < Natural'Last;

   --  Store one wave packet (Table 47 order), advancing the state.
   procedure Encode_Next
     (C : in out Wave13_Context; S : in out Stream;
      Buf : in out Byte_Buffer; Pos : in out Natural;
      P : Packet; Ok : in out Boolean)
     with Pre => Buf'First = 0 and then Buf'Last < Natural'Last;

end Laz_Spot.Wave13;
