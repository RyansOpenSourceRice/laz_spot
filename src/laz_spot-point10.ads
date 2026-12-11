with Interfaces; use Interfaces;
with Las_Spot.Types; use Las_Spot.Types;
with Las_Spot.Point_Format_0; use Las_Spot.Point_Format_0;
with Laz_Spot.Arithmetic; use Laz_Spot.Arithmetic;
with Laz_Spot.Integers; use Laz_Spot.Integers;

--  Point10-item decode (LAZ 1.4 R1 clause 13.1, version 2): the
--  shared prefix of LAS formats 0-5. One context holds every field
--  codec (symbol tables keyed per Table 34, integer banks shared per
--  field), the intensity/Z histories, the X/Y streaming medians, and
--  the previous point. The first chunk item is uncompressed (parsed
--  by Las_Spot.Point_Format_0.Parse) and seeds Init_Context; every
--  later point flows through Decode_Next. Encode_Next mirrors the
--  field order so tests round-trip synthetic streams.
--
--  Instance-order note: R1 names "one instance for n = 1, one for
--  n /= 1" for dX without numbering them; this package uses 1 for
--  single-return pulses and 0 otherwise (matching the dY/dZ +1
--  convention). Flag for verification against reference files.
package Laz_Spot.Point10
  with SPARK_Mode => On
is
   --  Streaming median over the last differences (R1 Figure 24):
   --  five ordered values, median is element 2, insertions drop one
   --  end per the direction rule.
   type Sorted_Five is array (0 .. 4) of Integer_32;

   type Streaming_Median is record
      Vals      : Sorted_Five := [others => 0];
      Drop_High : Boolean := True;
   end record;

   function Median_Of (M : Streaming_Median) return Integer_32 is
     (M.Vals (2));

   procedure Median_Insert (M : in out Streaming_Median; V : Integer_32);

   subtype M_Range is Natural range 0 .. 15;
   subtype L_Range is Natural range 0 .. 7;
   subtype BB_Range is Natural range 0 .. 255;

   --  m (return combo) and l (return level) from Bit-Byte
   --  (R1 Figure 23), indexed [n][r].
   type Map_Row is array (0 .. 7) of M_Range;
   type Map_8x8 is array (0 .. 7) of Map_Row;
   type Level_Row is array (0 .. 7) of L_Range;
   type Level_8x8 is array (0 .. 7) of Level_Row;

   Return_Map : constant Map_8x8 :=
     [[15, 14, 13, 12, 11, 10, 9, 8],
      [14, 0, 1, 3, 6, 10, 10, 9],
      [13, 1, 2, 4, 7, 11, 11, 10],
      [12, 3, 4, 5, 8, 12, 12, 11],
      [11, 6, 7, 8, 9, 13, 13, 12],
      [10, 10, 11, 12, 13, 14, 14, 13],
      [9, 10, 11, 12, 13, 14, 15, 14],
      [8, 9, 10, 11, 12, 13, 14, 15]];

   Return_Level : constant Level_8x8 :=
     [[0, 1, 2, 3, 4, 5, 6, 7],
      [1, 0, 1, 2, 3, 4, 5, 6],
      [2, 1, 0, 1, 2, 3, 4, 5],
      [3, 2, 1, 0, 1, 2, 3, 4],
      [4, 3, 2, 1, 0, 1, 2, 3],
      [5, 4, 3, 2, 1, 0, 1, 2],
      [6, 5, 4, 3, 2, 1, 0, 1],
      [7, 6, 5, 4, 3, 2, 1, 0]];

   type Intensity_History is array (M_Range) of Unsigned_16;
   type Z_History is array (L_Range) of Integer_32;
   type Median_Bank is array (M_Range) of Streaming_Median;

   type BB_Codecs is array (BB_Range) of Symbol_Codec (Symbols => 256);
   type Scan_Codecs is array (0 .. 1) of Symbol_Codec (Symbols => 256);
   type Intensity_Instances is array (0 .. 3) of Integer_Instance;
   type X_Instances is array (0 .. 1) of Integer_Instance;
   type Y_Instances is array (0 .. 21) of Integer_Instance;
   type Z_Instances is array (0 .. 19) of Integer_Instance;

   type Point10_Context is record
      Changed   : Symbol_Codec (Symbols => 64);
      Bit_Byte  : BB_Codecs := [others => <>];
      Class     : BB_Codecs := [others => <>];
      Scan      : Scan_Codecs := [others => <>];
      User_Data : BB_Codecs := [others => <>];
      Int_Bank  : Corrector_Bank;
      Int_I     : Intensity_Instances;
      Src_Bank  : Corrector_Bank;
      Src_I     : Integer_Instance;
      X_Bank    : Corrector_Bank;
      X_I       : X_Instances;
      Y_Bank    : Corrector_Bank;
      Y_I       : Y_Instances;
      Z_Bank    : Corrector_Bank;
      Z_I       : Z_Instances;
      Int_H     : Intensity_History := [others => 0];
      Z_H       : Z_History := [others => 0];
      Med_X     : Median_Bank :=
        [others => (Vals => [others => 0], Drop_High => True)];
      Med_Y     : Median_Bank :=
        [others => (Vals => [others => 0], Drop_High => True)];
      Prev      : Point_0;
   end record;

   --  (Re)start a context. First is the chunk's uncompressed lead
   --  item: it becomes Prev, while intensity/Z histories and
   --  medians start empty (R1 ignores First for those).
   procedure Init_Context (C : out Point10_Context; First : Point_0);

   --  Next compressed point from the stream (Table 34 order).
   procedure Decode_Next
     (C : in out Point10_Context; S : in out Stream;
      Buf : Byte_Buffer; Pos : in out Natural;
      P : out Point_0; Ok : in out Boolean)
     with Pre => Buf'First = 0
       and then Buf'Last < Natural'Last
       and then S.Length > 0
       and then Pos <= Buf'Length;

   --  Store one point (Table 34 order), advancing the same state.
   procedure Encode_Next
     (C : in out Point10_Context; S : in out Stream;
      Buf : in out Byte_Buffer; Pos : in out Natural;
      P : Point_0; Ok : in out Boolean)
     with Pre => Buf'First = 0
       and then Buf'Last < Natural'Last
       and then S.Length > 0
       and then Pos <= Buf'Length;

end Laz_Spot.Point10;
