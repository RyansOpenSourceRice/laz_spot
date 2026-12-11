with Interfaces; use Interfaces;
with Las_Spot.Types; use Las_Spot.Types;
with Las_Spot.Point_Format_6; use Las_Spot.Point_Format_6;
with Laz_Spot.Arithmetic; use Laz_Spot.Arithmetic;
with Laz_Spot.Integers; use Laz_Spot.Integers;
with Laz_Spot.Point10; use Laz_Spot.Point10;

--  Point14-item decode (LAZ 1.4 R1 clause 14.1, version 3): the
--  shared prefix of formats 6-10. Four scanner-channel contexts,
--  each a full copy of every codec, integer bank, history, median
--  bank, and GPS reference frame set (R1 12.2). The previous item
--  is always the previous item of the active context; a switch
--  copies the current previous item in as the new context's
--  initial item (seeding Z/intensity histories and GPS frame 0,
--  never the medians).
--
--  Fields live on nine layer streams (R1 Table 32 order); absent
--  layers read as the chunk-first item's values (R1 11.7).
--  Encode_Point mirrors the field order over nine streams (all
--  layers written) so tests round-trip synthetic chunks.
--
--  dX instance-order note (same as Point10): R1 names the two
--  instances only as "n = 1" vs "n /= 1"; single-return pulses use
--  instance 1. Flag for verification against reference files.
package Laz_Spot.Point14
  with SPARK_Mode => On
is
   subtype M6_Range is Natural range 0 .. 5;
   subtype L8_Range is Natural range 0 .. 7;

   --  m (return combo, 0..5) and l (return level, 0..7) from
   --  Number-of-returns n and Return-number r (R1 Figure 26).
   type Map_Row_16 is array (0 .. 15) of M6_Range;
   type Map_16x16 is array (0 .. 15) of Map_Row_16;
   type Level_Row_16 is array (0 .. 15) of L8_Range;
   type Level_16x16 is array (0 .. 15) of Level_Row_16;

   Return_Map_6 : constant Map_16x16 :=
     [[0, 1, 2, 3, 4, 5, 3, 4, 4, 5, 5, 5, 5, 5, 5, 5],
      [1, 0, 1, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3],
      [2, 1, 2, 4, 4, 4, 4, 4, 4, 4, 4, 3, 3, 3, 3, 3],
      [3, 3, 4, 5, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4],
      [4, 3, 4, 4, 5, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4],
      [5, 3, 4, 4, 4, 5, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4],
      [3, 3, 4, 4, 4, 4, 5, 4, 4, 4, 4, 4, 4, 4, 4, 4],
      [4, 3, 4, 4, 4, 4, 4, 5, 4, 4, 4, 4, 4, 4, 4, 4],
      [4, 3, 4, 4, 4, 4, 4, 4, 5, 4, 4, 4, 4, 4, 4, 4],
      [5, 3, 4, 4, 4, 4, 4, 4, 4, 5, 4, 4, 4, 4, 4, 4],
      [5, 3, 4, 4, 4, 4, 4, 4, 4, 4, 5, 4, 4, 4, 4, 4],
      [5, 3, 3, 4, 4, 4, 4, 4, 4, 4, 4, 5, 5, 4, 4, 4],
      [5, 3, 3, 4, 4, 4, 4, 4, 4, 4, 4, 5, 5, 5, 4, 4],
      [5, 3, 3, 4, 4, 4, 4, 4, 4, 4, 4, 4, 5, 5, 5, 4],
      [5, 3, 3, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 5, 5, 5],
      [5, 3, 3, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 5, 5]];

   Return_Lvl_8 : constant Level_16x16 :=
     [[0, 1, 2, 3, 4, 5, 6, 7, 7, 7, 7, 7, 7, 7, 7, 7],
      [1, 0, 1, 2, 3, 4, 5, 6, 7, 7, 7, 7, 7, 7, 7, 7],
      [2, 1, 0, 1, 2, 3, 4, 5, 6, 7, 7, 7, 7, 7, 7, 7],
      [3, 2, 1, 0, 1, 2, 3, 4, 5, 6, 7, 7, 7, 7, 7, 7],
      [4, 3, 2, 1, 0, 1, 2, 3, 4, 5, 6, 7, 7, 7, 7, 7],
      [5, 4, 3, 2, 1, 0, 1, 2, 3, 4, 5, 6, 7, 7, 7, 7],
      [6, 5, 4, 3, 2, 1, 0, 1, 2, 3, 4, 5, 6, 7, 7, 7],
      [7, 6, 5, 4, 3, 2, 1, 0, 1, 2, 3, 4, 5, 6, 7, 7],
      [7, 7, 6, 5, 4, 3, 2, 1, 0, 1, 2, 3, 4, 5, 6, 7],
      [7, 7, 7, 6, 5, 4, 3, 2, 1, 0, 1, 2, 3, 4, 5, 6],
      [7, 7, 7, 7, 6, 5, 4, 3, 2, 1, 0, 1, 2, 3, 4, 5],
      [7, 7, 7, 7, 7, 6, 5, 4, 3, 2, 1, 0, 1, 2, 3, 4],
      [7, 7, 7, 7, 7, 7, 6, 5, 4, 3, 2, 1, 0, 1, 2, 3],
      [7, 7, 7, 7, 7, 7, 7, 6, 5, 4, 3, 2, 1, 0, 1, 2],
      [7, 7, 7, 7, 7, 7, 7, 7, 6, 5, 4, 3, 2, 1, 0, 1],
      [7, 7, 7, 7, 7, 7, 7, 7, 7, 6, 5, 4, 3, 2, 1, 0]];

   subtype Scanner_Ctx is Natural range 0 .. 3;
   subtype Cpr_Range is Natural range 0 .. 3;
   subtype Cprgps_Range is Natural range 0 .. 7;
   subtype Mgps_Range is Natural range 0 .. 11;

   --  One layer stream per Table 32 entry 1..9.
   type Stream_Array_9 is array (1 .. 9) of Stream;
   type Layer_Set is array (1 .. 9) of Boolean;

   --  One byte buffer per layer (always 0-based; sizes vary per
   --  chunk, so the nine bounds are discriminants and every object
   --  is constrained). Cursors into them travel separately.
   subtype Layer_Size is Natural range 0 .. Natural'Last - 1;

   type Layer_Buffers
     (N1, N2, N3, N4, N5, N6, N7, N8, N9 : Layer_Size)
   is record
      B1 : Byte_Buffer (0 .. N1);
      B2 : Byte_Buffer (0 .. N2);
      B3 : Byte_Buffer (0 .. N3);
      B4 : Byte_Buffer (0 .. N4);
      B5 : Byte_Buffer (0 .. N5);
      B6 : Byte_Buffer (0 .. N6);
      B7 : Byte_Buffer (0 .. N7);
      B8 : Byte_Buffer (0 .. N8);
      B9 : Byte_Buffer (0 .. N9);
   end record;

   type Layer_Positions is array (1 .. 9) of Natural;

   type Changed_Array is array (0 .. 7) of Symbol_Codec (Symbols => 128);
   type NumRet_Array is array (0 .. 15) of Symbol_Codec (Symbols => 16);
   type RetDiff_Array is array (0 .. 15) of Symbol_Codec (Symbols => 16);
   type Class_Array is array (0 .. 63) of Symbol_Codec (Symbols => 256);
   type Flag_Array is array (0 .. 63) of Symbol_Codec (Symbols => 64);
   type User_Array is array (0 .. 63) of Symbol_Codec (Symbols => 256);

   type Cpr_Instances is array (Cpr_Range) of Integer_Instance;
   type Scan_Instances is array (0 .. 1) of Integer_Instance;
   type X_Instances is array (0 .. 1) of Integer_Instance;
   type Y_Instances is array (0 .. 21) of Integer_Instance;
   type Z_Instances is array (0 .. 19) of Integer_Instance;
   type Gps_Instances is array (0 .. 8) of Integer_Instance;

   type Intensity_History is array (Mgps_Range) of Unsigned_16;
   type Z_History is array (0 .. 7) of Integer_32;
   type Median_Bank_12 is array (Mgps_Range) of Streaming_Median;

   type Gps_Delta_Array is array (0 .. 3) of Integer_32;
   type Gps_Counter_Array is array (0 .. 3) of Natural;
   type Gps_Prev_Array is array (0 .. 3) of Unsigned_64;

   type Scanner_State is record
      Changed  : Changed_Array;
      ScanCh   : Symbol_Codec (Symbols => 3);
      NumRet   : NumRet_Array;
      RetSame  : Symbol_Codec (Symbols => 13);
      RetDiff  : RetDiff_Array;
      X_Bank   : Corrector_Bank;
      X_I      : X_Instances;
      Y_Bank   : Corrector_Bank;
      Y_I      : Y_Instances;
      Z_Bank   : Corrector_Bank;
      Z_I      : Z_Instances;
      Class    : Class_Array;
      Flags    : Flag_Array;
      Int_Bank : Corrector_Bank;
      Int_I    : Cpr_Instances;
      Scan_Bank : Corrector_Bank;
      Scan_I   : Scan_Instances;
      User     : User_Array;
      Src_Bank : Corrector_Bank;
      Src_I    : Integer_Instance;
      Gps_Case : Symbol_Codec (Symbols => 515);
      Gps_D0   : Symbol_Codec (Symbols => 5);
      Gps_Bank : Corrector_Bank;
      Gps_I    : Gps_Instances;
      Prev     : Point_6;
      Int_H    : Intensity_History := [others => 0];
      Z_H      : Z_History := [others => 0];
      Med_X    : Median_Bank_12 :=
        [others => (Vals => [others => 0], Drop_High => True)];
      Med_Y    : Median_Bank_12 :=
        [others => (Vals => [others => 0], Drop_High => True)];
      G_Delta  : Gps_Delta_Array := [others => 0];
      G_Cnt    : Gps_Counter_Array := [others => 0];
      G_Prev   : Gps_Prev_Array := [others => 0];
      G_Frame  : Natural range 0 .. 3 := 0;
      Used     : Boolean := False;
   end record;

   type Scanner_Bank is array (Scanner_Ctx) of Scanner_State;

   type Point14_Context is record
      Ctx          : Scanner_Bank;
      Cur          : Scanner_Ctx := 0;
      Last_Channel : Scanner_Ctx := 0;
      Last_Cprgps  : Cprgps_Range := 0;
   end record;

   --  cpr (return class 0..3) from return number r and count n.
   function Cpr_Of (R, N : Natural) return Cpr_Range is
     (if R = 1 and N < 2 then 3
      elsif R = 1 then 2
      elsif R >= N then 1
      else 0);

   --  (Re)start a context. First is the chunk's uncompressed lead
   --  item; its scanner channel selects the first active context.
   procedure Init_Context (C : out Point14_Context; First : Point_6);

   --  Next point from nine layer streams. Absent layers read as the
   --  chunk-first item's values. Table 49 order within layers.
   procedure Decode_Point
     (C : in out Point14_Context; Ss : in out Stream_Array_9;
      Bs : Layer_Buffers; Qs : in out Layer_Positions;
      Present : Layer_Set; First : Point_6;
      P : out Point_6; Ok : in out Boolean);

   --  Store one point over nine layer streams (all layers written).
   procedure Encode_Point
     (C : in out Point14_Context; Ss : in out Stream_Array_9;
      Bs : in out Layer_Buffers; Qs : in out Layer_Positions;
      P : Point_6; Ok : in out Boolean);

end Laz_Spot.Point14;
