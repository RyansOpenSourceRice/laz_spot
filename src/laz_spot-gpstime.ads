with Interfaces; use Interfaces;
with Las_Spot.Types; use Las_Spot.Types;
with Laz_Spot.Arithmetic; use Laz_Spot.Arithmetic;
with Laz_Spot.Integers; use Laz_Spot.Integers;

--  GPSTime11-item decode (LAZ 1.4 R1 clause 13.2, version 2): the GPS
--  time of formats 1, 3, 4 and 5. Doubles are handled as 64-bit
--  patterns with four prediction reference frames (delta, counter,
--  previous). The 516-symbol case codec and the 6-symbol
--  case_0delta codec select the predictor; nine integer-compressor
--  instances share one bank for the low 32 bits, with a raw 32-bit
--  field for full stores. Encode_Next mirrors the cases so tests
--  round-trip synthetic time series, including reference-frame
--  switches (a second switch or a full store in second position
--  fails the decode - both are forbidden by R1 as non-first
--  entries).
package Laz_Spot.Gpstime
  with SPARK_Mode => On
is
   subtype Frame_Index is Natural range 0 .. 3;
   subtype Low_Instance is Natural range 0 .. 8;

   type Delta_Array is array (Frame_Index) of Integer_32;
   type Counter_Array is array (Frame_Index) of Natural;
   type Prev_Array is array (Frame_Index) of Unsigned_64;

   type Low_Instances is array (Low_Instance) of Integer_Instance;

   type Gpstime_Context is record
      Case_C   : Symbol_Codec (Symbols => 516);
      D0_C     : Symbol_Codec (Symbols => 6);
      Low_Bank : Corrector_Bank;
      Low_I    : Low_Instances;
      Deltas   : Delta_Array := [others => 0];
      Counter  : Counter_Array := [others => 0];
      Prev     : Prev_Array := [others => 0];
      Frame    : Frame_Index := 0;
   end record;

   --  (Re)start a context. First seeds previous[0]; all deltas,
   --  counters, and other frames start at 0 (R1 13.2).
   procedure Init_Context (C : out Gpstime_Context; First : IEEE_Float_64);

   --  Next GPS time from the stream (Table 37 order).
   procedure Decode_Next
     (C : in out Gpstime_Context; S : in out Stream;
      Buf : Byte_Buffer; Pos : in out Natural;
      G : out IEEE_Float_64; Ok : in out Boolean)
     with Pre => Buf'First = 0 and then Buf'Last < Natural'Last;

   --  Store one GPS time (Table 37 order), advancing the same state.
   procedure Encode_Next
     (C : in out Gpstime_Context; S : in out Stream;
      Buf : in out Byte_Buffer; Pos : in out Natural;
      G : IEEE_Float_64; Ok : in out Boolean)
     with Pre => Buf'First = 0 and then Buf'Last < Natural'Last;

end Laz_Spot.Gpstime;
