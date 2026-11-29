with Interfaces; use Interfaces;
with Las_Spot.Types;
with Laz_Spot.Arithmetic;

--  Integer compressor (LAZ 1.4 R1 clause 10.5): adaptive k-coding
--  with corrector symbols plus raw low bits, for signed 32-bit and
--  unsigned 8/16-bit differences. One codec type serves all three
--  widths; Init selects the k-symbol count (n + 1).
package Laz_Spot.Integers
  with SPARK_Mode => On
is
   use Laz_Spot.Arithmetic;

   subtype Width_Bits is Natural range 8 .. 32;

   --  31 correctors (k = 1 .. 31); k = 0 uses the inline bit codec,
   --  k = 32 stores nothing (value is Integer_32'First).
   Max_Corrector : constant := 31;

   type Corrector_Bank is array (1 .. Max_Corrector) of Symbol_Codec;

   type Integer_Codec is record
      Bits               : Width_Bits := 32;
      K                  : Symbol_Codec;
      Correctors         : Corrector_Bank;
      Bit_0_Count        : Natural := 0;
      Bit_Count          : Natural := 0;
      Bit_0_Prob         : Natural := 0;
      Bit_Update_Cycle   : Natural := 0;
      Bits_Until_Update  : Natural := 0;
   end record;

   --  Difference with 32-bit wrap (Figures 19-21).
   function IDiff32 (Pred, Value : Integer_32) return Integer_32;

   --  Sum with 32-bit wrap (Figure 16).
   function ISum32 (Pred, C : Integer_32) return Integer_32;

   --  Unsigned 16-bit difference mapped to -2**15 .. 2**15 - 1.
   function IDiff16 (Pred, Value : Unsigned_16) return Integer_32;

   --  Unsigned 16-bit sum with range mapping.
   function ISum16 (Pred : Unsigned_16; C : Integer_32)
     return Unsigned_16;

   --  Unsigned 8-bit difference mapped to -2**7 .. 2**7 - 1.
   function IDiff8 (Pred, Value : Unsigned_8) return Integer_32;

   --  Unsigned 8-bit sum with range mapping.
   function ISum8 (Pred : Unsigned_8; C : Integer_32) return Unsigned_8;

   --  Tightest k with c in [-(2**k - 1), 2**k] (k = 32 only for
   --  Integer_32'First; k = 0 covers 0 and 1).
   function Find_K (C : Integer_32) return Natural;

   --  (Re)start a codec for 8-, 16-, or 32-bit differences.
   procedure Init_Codec (C : out Integer_Codec; Bits : Width_Bits);

   --  Encode/decode one signed 32-bit difference (k tables sized
   --  for 32 bits; call after Init_Codec (C, 32)).
   procedure Encode_I32
     (C : in out Integer_Codec; S : in out Stream;
      Buf : in out Las_Spot.Types.Byte_Buffer; Pos : in out Natural;
      Pred, Value : Integer_32; Ok : in out Boolean)
     with Pre => Buf'First = 0 and then C.Bits = 32;

   procedure Decode_I32
     (C : in out Integer_Codec; S : in out Stream;
      Buf : Las_Spot.Types.Byte_Buffer; Pos : in out Natural;
      Pred : Integer_32; Value : out Integer_32; Ok : in out Boolean)
     with Pre => Buf'First = 0 and then C.Bits = 32;

   --  Unsigned 16-bit differences (call after Init_Codec (C, 16)).
   procedure Encode_I16
     (C : in out Integer_Codec; S : in out Stream;
      Buf : in out Las_Spot.Types.Byte_Buffer; Pos : in out Natural;
      Pred, Value : Unsigned_16; Ok : in out Boolean)
     with Pre => Buf'First = 0 and then C.Bits = 16;

   procedure Decode_I16
     (C : in out Integer_Codec; S : in out Stream;
      Buf : Las_Spot.Types.Byte_Buffer; Pos : in out Natural;
      Pred : Unsigned_16; Value : out Unsigned_16; Ok : in out Boolean)
     with Pre => Buf'First = 0 and then C.Bits = 16;

   --  Unsigned 8-bit differences (call after Init_Codec (C, 8)).
   procedure Encode_I8
     (C : in out Integer_Codec; S : in out Stream;
      Buf : in out Las_Spot.Types.Byte_Buffer; Pos : in out Natural;
      Pred, Value : Unsigned_8; Ok : in out Boolean)
     with Pre => Buf'First = 0 and then C.Bits = 8;

   procedure Decode_I8
     (C : in out Integer_Codec; S : in out Stream;
      Buf : Las_Spot.Types.Byte_Buffer; Pos : in out Natural;
      Pred : Unsigned_8; Value : out Unsigned_8; Ok : in out Boolean)
     with Pre => Buf'First = 0 and then C.Bits = 8;

end Laz_Spot.Integers;
