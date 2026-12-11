with Interfaces; use Interfaces;
with Las_Spot.Types;
with Laz_Spot.Arithmetic;

--  Integer compressor (LAZ 1.4 R1 clause 10.5): adaptive k-coding
--  with corrector symbols plus raw low bits, for signed 32-bit and
--  unsigned 8/16-bit differences.
--
--  Sharing model (R1 10.5.1, 10.5.2 Table 18): one field owns ONE
--  corrector bank (the k = 0 bit codec plus the 31 corrector codecs),
--  shared by all instances of the field within a context; each
--  instance owns only its k distribution. The raw codec is stateless.
package Laz_Spot.Integers
  with SPARK_Mode => On
is
   use Laz_Spot.Arithmetic;

   subtype Width_Bits is Natural range 8 .. 32;

   --  31 correctors (k = 1 .. 31); k = 0 uses the bank bit codec,
   --  k = 32 stores nothing (value is Integer_32'First). Small
   --  correctors are individually constrained so a bank has a
   --  fixed, small footprint (no maximum-size allocation).
   Max_Corrector : constant := 31;

   type Large_Correctors is
     array (8 .. Max_Corrector) of Symbol_Codec (Symbols => 256);

   --  Shared corrector state for one field (one context).
   type Corrector_Bank is record
      Bits : Bit_Codec;
      C002 : Symbol_Codec (Symbols => 2);
      C004 : Symbol_Codec (Symbols => 4);
      C008 : Symbol_Codec (Symbols => 8);
      C016 : Symbol_Codec (Symbols => 16);
      C032 : Symbol_Codec (Symbols => 32);
      C064 : Symbol_Codec (Symbols => 64);
      C128 : Symbol_Codec (Symbols => 128);
      C256 : Large_Correctors;
   end record;

   --  Per-instance state: the field value selects the instance, and
   --  only that instance's k distribution advances.
   type Integer_Instance is record
      Bits : Width_Bits := 32;
      K    : Symbol_Codec;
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

   --  (Re)start the shared corrector bank for one field.
   procedure Init_Bank (B : out Corrector_Bank);

   --  (Re)start one instance for 8-, 16-, or 32-bit differences.
   procedure Init_Instance (I : out Integer_Instance; Bits : Width_Bits)
     with Post => I.Bits = Bits and then I.K.Symbols = Bits + 1;

   --  Encode one pre-differenced value, reporting the k used
   --  (callers needing k-chained instance selection, e.g. Point10
   --  dY/dZ, read K_Used; the value mapping is R1 Figure 21).
   procedure Encode_Diff
     (Bank : in out Corrector_Bank; Inst : in out Integer_Instance;
      S : in out Stream;
      Buf : in out Las_Spot.Types.Byte_Buffer; Pos : in out Natural;
      C_Value : Integer_32; K_Used : out Natural; Ok : in out Boolean)
     with Pre => Buf'First = 0 and then Buf'Last < Natural'Last,
       Post => Inst.Bits = Inst.Bits'Old and then K_Used <= 32;

   --  Decode one value, reporting the k used (R1 Figure 20).
   procedure Decode_Diff
     (Bank : in out Corrector_Bank; Inst : in out Integer_Instance;
      S : in out Stream;
      Buf : Las_Spot.Types.Byte_Buffer; Pos : in out Natural;
      C_Value : out Integer_32; K_Used : out Natural;
      Ok : in out Boolean)
     with Pre => Buf'First = 0 and then Buf'Last < Natural'Last,
       Post => Inst.Bits = Inst.Bits'Old and then K_Used <= 32;

   --  Encode/decode one signed 32-bit difference (call after
   --  Init_Instance (I, 32)).
   procedure Encode_I32
     (Bank : in out Corrector_Bank; Inst : in out Integer_Instance;
      S : in out Stream;
      Buf : in out Las_Spot.Types.Byte_Buffer; Pos : in out Natural;
      Pred, Value : Integer_32; Ok : in out Boolean)
     with Pre => Buf'First = 0 and then Buf'Last < Natural'Last,
       Post => Inst.Bits = Inst.Bits'Old;

   procedure Decode_I32
     (Bank : in out Corrector_Bank; Inst : in out Integer_Instance;
      S : in out Stream;
      Buf : Las_Spot.Types.Byte_Buffer; Pos : in out Natural;
      Pred : Integer_32; Value : out Integer_32; Ok : in out Boolean)
     with Pre => Buf'First = 0 and then Buf'Last < Natural'Last,
       Post => Inst.Bits = Inst.Bits'Old;

   --  Unsigned 16-bit differences (call after Init_Instance (I, 16)).
   procedure Encode_I16
     (Bank : in out Corrector_Bank; Inst : in out Integer_Instance;
      S : in out Stream;
      Buf : in out Las_Spot.Types.Byte_Buffer; Pos : in out Natural;
      Pred, Value : Unsigned_16; Ok : in out Boolean)
     with Pre => Buf'First = 0 and then Buf'Last < Natural'Last,
       Post => Inst.Bits = Inst.Bits'Old;

   procedure Decode_I16
     (Bank : in out Corrector_Bank; Inst : in out Integer_Instance;
      S : in out Stream;
      Buf : Las_Spot.Types.Byte_Buffer; Pos : in out Natural;
      Pred : Unsigned_16; Value : out Unsigned_16; Ok : in out Boolean)
     with Pre => Buf'First = 0 and then Buf'Last < Natural'Last,
       Post => Inst.Bits = Inst.Bits'Old;

   --  Unsigned 8-bit differences (call after Init_Instance (I, 8)).
   procedure Encode_I8
     (Bank : in out Corrector_Bank; Inst : in out Integer_Instance;
      S : in out Stream;
      Buf : in out Las_Spot.Types.Byte_Buffer; Pos : in out Natural;
      Pred, Value : Unsigned_8; Ok : in out Boolean)
     with Pre => Buf'First = 0 and then Buf'Last < Natural'Last,
       Post => Inst.Bits = Inst.Bits'Old;

   procedure Decode_I8
     (Bank : in out Corrector_Bank; Inst : in out Integer_Instance;
      S : in out Stream;
      Buf : Las_Spot.Types.Byte_Buffer; Pos : in out Natural;
      Pred : Unsigned_8; Value : out Unsigned_8; Ok : in out Boolean)
     with Pre => Buf'First = 0 and then Buf'Last < Natural'Last,
       Post => Inst.Bits = Inst.Bits'Old;

end Laz_Spot.Integers;
