with Interfaces; use Interfaces;
with Las_Spot.Types; use Las_Spot.Types;

--  Integer range coder core (LAZ 1.4 R1 clauses 9-10.4): the shared
--  data stream plus generic symbol, single-bit, and raw codecs, each
--  with an encoder and a decoder side. All state lives in caller
--  records; all stream bytes flow through caller buffers with an
--  explicit cursor, so corrupt input surfaces as Ok = False, never
--  as an exception or a hang (zero-width intervals fail cleanly).
--
--  Clean-room Ada from the published pseudocode; no LASzip code.
package Laz_Spot.Arithmetic
  with SPARK_Mode => On
is
   --  Largest symbol alphabet in R1: the GPSTime "case" arrays
   --  need 516 symbols (13.2 Table 38) and 515 (Point14 GPS case,
   --  Table 51); everything else is <= 256. Caps worst-case codec
   --  storage so constrained declarations stay small.
   Max_Symbols : constant := 516;

   subtype Symbol_Count is Natural range 1 .. Max_Symbols;

   type Count_Array is array (Natural range <>) of Natural;
   type Dist_Array is array (Natural range <>) of Natural;

   --  Current interval of one data stream (R1 Table 15).
   type Stream is record
      Value  : Unsigned_32 := 0;
      Base   : Unsigned_32 := 0;
      Length : Unsigned_32 := 16#FFFF_FFFF#;
   end record;

   --  Adaptive symbol distribution over Symbols outcomes. Storage
   --  is sized by the discriminant (plus one spare slot the codec
   --  never touches), so a 256-instance field context stays out of
   --  the megabyte range.
   type Symbol_Codec (Symbols : Symbol_Count := 2) is record
      Counts               : Count_Array (0 .. Symbols) :=
        [others => 1];
      Dist                 : Dist_Array (0 .. Symbols) :=
        [others => 0];
      Update_Cycle         : Natural := 0;
      Symbols_Until_Update : Natural := 0;
   end record;

   --  Constrained views of the codec at each symbol count in use. An
   --  object of one of these subtypes has a static discriminant, so the
   --  prover sees fixed array bounds instead of a dynamic invariant.
   subtype Codec_2   is Symbol_Codec (Symbols => 2);
   subtype Codec_3   is Symbol_Codec (Symbols => 3);
   subtype Codec_4   is Symbol_Codec (Symbols => 4);
   subtype Codec_5   is Symbol_Codec (Symbols => 5);
   subtype Codec_6   is Symbol_Codec (Symbols => 6);
   subtype Codec_8   is Symbol_Codec (Symbols => 8);
   subtype Codec_13  is Symbol_Codec (Symbols => 13);
   subtype Codec_16  is Symbol_Codec (Symbols => 16);
   subtype Codec_32  is Symbol_Codec (Symbols => 32);
   subtype Codec_64  is Symbol_Codec (Symbols => 64);
   subtype Codec_128 is Symbol_Codec (Symbols => 128);
   subtype Codec_256 is Symbol_Codec (Symbols => 256);
   subtype Codec_515 is Symbol_Codec (Symbols => 515);
   subtype Codec_516 is Symbol_Codec (Symbols => 516);

   --  Adaptive single-bit distribution (R1 Table 17).
   type Bit_Codec is record
      Bit_0_Count      : Natural := 0;
      Bit_Count        : Natural := 0;
      Bit_0_Prob       : Natural := 0;
      Update_Cycle     : Natural := 0;
      Bits_Until_Update : Natural := 0;
   end record;

   --  Prime a decoder from the first 4 stream bytes (big-endian).
   procedure Decode_Init
     (S : out Stream; Buf : Byte_Buffer; Pos : in out Natural;
      Ok : in out Boolean)
     with Pre => Buf'First = 0 and then Buf'Last < Natural'Last,
          Post => S.Length > 0;

   --  Prime an encoder (empty base, full length).
   procedure Encode_Init (S : out Stream);

   --  (Re)start a symbol codec over 1 .. 1024 outcomes.
   procedure Init_Symbols (E : out Symbol_Codec; Symbols : Natural)
     with Pre => Symbols in 1 .. Max_Symbols;

   --  (Re)start a bit codec (uniform 1/2 split).
   procedure Init_Bits (B : out Bit_Codec);

   --  Next adaptive symbol from the stream (Figure 8).
   procedure Decode_Symbol
     (E : in out Symbol_Codec; S : in out Stream; Buf : Byte_Buffer;
      Pos : in out Natural; Symbol : out Natural; Ok : in out Boolean)
     with Pre => Buf'First = 0
       and then Buf'Last < Natural'Last,
       Post => Symbol < E.Symbols and then (if Ok then S.Length > 0);

   --  Store a symbol (Figure 9). Caller contract: a valid outcome.
   procedure Encode_Symbol
     (E : in out Symbol_Codec; S : in out Stream; Buf : in out Byte_Buffer;
      Pos : in out Natural; Symbol : Natural; Ok : in out Boolean)
     with Pre => Buf'First = 0
       and then Buf'Last < Natural'Last,
          Post => (if Ok then S.Length > 0 and then Pos <= Buf'Length);

   --  Next adaptive bit (Figure 12).
   procedure Decode_Bit
     (B : in out Bit_Codec; S : in out Stream; Buf : Byte_Buffer;
      Pos : in out Natural; Bit : out Boolean; Ok : in out Boolean)
     with Pre => Buf'First = 0
       and then Buf'Last < Natural'Last;

   --  Store a bit (Figure 13).
   procedure Encode_Bit
     (B : in out Bit_Codec; S : in out Stream; Buf : in out Byte_Buffer;
      Pos : in out Natural; Bit : Boolean; Ok : in out Boolean)
     with Pre => Buf'First = 0
       and then Buf'Last < Natural'Last;

   --  Raw bits, lowest chunk first past 19 bits (Figure 14).
   procedure Read_Bits
     (S : in out Stream; Buf : Byte_Buffer; Pos : in out Natural;
      Count : Natural; Value : out Unsigned_64; Ok : in out Boolean)
     with Pre => Buf'First = 0
       and then Buf'Last < Natural'Last
       and then Count in 1 .. 64,
          Post => (if Ok then S.Length > 0);

   --  Raw bits, lowest chunk first past 19 bits (Figure 15).
   procedure Write_Bits
     (S : in out Stream; Buf : in out Byte_Buffer; Pos : in out Natural;
      Count : Natural; Value : Unsigned_64; Ok : in out Boolean)
     with Pre => Buf'First = 0
       and then Buf'Last < Natural'Last
       and then Count in 1 .. 64
       and then (Count = 64 or else Value < 2 ** Count),
          Post => (if Ok then S.Length > 0 and then Pos <= Buf'Length);

   --  Flush the encoder tail (Figure 5).
   procedure Finalize_Encode
     (S : in out Stream; Buf : in out Byte_Buffer; Pos : in out Natural;
      Ok : in out Boolean)
     with Pre => Buf'First = 0 and then Buf'Last < Natural'Last;

end Laz_Spot.Arithmetic;
