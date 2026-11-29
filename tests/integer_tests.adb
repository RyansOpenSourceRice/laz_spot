with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases; use AUnit.Test_Cases;
with Interfaces; use Interfaces;
with Las_Spot.Types; use Las_Spot.Types;
with Laz_Spot.Arithmetic; use Laz_Spot.Arithmetic;
with Laz_Spot.Integers; use Laz_Spot.Integers;

package body Integer_Tests is

   overriding function Name (T : Test) return Message_String is
      pragma Unreferenced (T);
   begin
      return Format ("Integer tests");
   end Name;

   procedure Check_Diff_Sum
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
   begin
      Assert (IDiff32 (0, 0) = 0, "Zero diff");
      Assert (IDiff32 (5, 5) = 0, "Equal diff");
      Assert (IDiff32 (0, -1) = -1, "Negative diff");
      Assert (IDiff32 (Integer_32'Last, Integer_32'First) = 1,
        "Wrap-around diff");
      Assert (ISum32 (Integer_32'Last, 1) = Integer_32'First,
        "Wrap-around sum");
      Assert (Find_K (0) = 0 and Find_K (1) = 0, "k(0/1) = 0");
      Assert (Find_K (-1) = 1 and Find_K (2) = 1, "k(-1/2) = 1");
      Assert (Find_K (-129) = 8, "k(-129) = 8");
      Assert (Find_K (Integer_32'First) = 32, "k(min) = 32");
      Assert (Find_K (Integer_32'Last) = 31, "k(max) = 31");
      Assert (IDiff16 (0, 16#FFFF#) = -1, "U16 wrap diff");
      Assert (ISum16 (0, -1) = 16#FFFF#, "U16 wrap sum");
      Assert (IDiff8 (0, 255) = -1, "U8 wrap diff");
      Assert (ISum8 (0, -1) = 255, "U8 wrap sum");
   end Check_Diff_Sum;

   procedure Check_I32_Round_Trip
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      type I32_16 is array (0 .. 15) of Integer_32;
      Sent : constant I32_16 :=
        [0, 1, -1, 2, -2, 127, -128, 32_767, -32_768, 1_000_000,
         -1_000_000, Integer_32'Last, Integer_32'First, 7, -7, 42];
      Buf  : Byte_Buffer (0 .. 1023) := [others => 0];
      Pos  : Natural := 0;
      Len  : Natural := 0;
      Got  : I32_16 := [others => 0];
      ES   : Stream;
      DS   : Stream;
      E    : Integer_Codec;
      D    : Integer_Codec;
      Pred : Integer_32 := 0;
      Back : Integer_32 := 0;
      Ok   : Boolean := True;
   begin
      Init_Codec (E, 32);
      Encode_Init (ES);
      for I in Sent'Range loop
         Encode_I32 (E, ES, Buf, Pos, Pred, Sent (I), Ok);
         Pred := Sent (I);
      end loop;
      Finalize_Encode (ES, Buf, Pos, Ok);
      Assert (Ok, "Encode I32 ok");
      Len := Pos;
      Assert (Len < 200, "32-bit diffs compress small");
      Pos := 0;
      Decode_Init (DS, Buf, Pos, Ok);
      Init_Codec (D, 32);
      Pred := 0;
      for I in Got'Range loop
         Decode_I32 (D, DS, Buf, Pos, Pred, Back, Ok);
         Got (I) := Back;
         Pred := Back;
      end loop;
      Assert (Ok, "Decode I32 ok");
      Assert (Got = Sent, "I32 round-trip");
   end Check_I32_Round_Trip;

   procedure Check_I16_Round_Trip
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      type U16_10 is array (0 .. 9) of Unsigned_16;
      Sent : constant U16_10 :=
        [0, 1, 255, 256, 32_767, 32_768, 65_535, 100, 50_000, 12_345];
      Buf  : Byte_Buffer (0 .. 511) := [others => 0];
      Pos  : Natural := 0;
      Got  : U16_10 := [others => 0];
      ES   : Stream;
      DS   : Stream;
      E    : Integer_Codec;
      D    : Integer_Codec;
      Pred : Unsigned_16 := 0;
      Back : Unsigned_16 := 0;
      Ok   : Boolean := True;
   begin
      Init_Codec (E, 16);
      Encode_Init (ES);
      for I in Sent'Range loop
         Encode_I16 (E, ES, Buf, Pos, Pred, Sent (I), Ok);
         Pred := Sent (I);
      end loop;
      Finalize_Encode (ES, Buf, Pos, Ok);
      Assert (Ok, "Encode I16 ok");
      Pos := 0;
      Decode_Init (DS, Buf, Pos, Ok);
      Init_Codec (D, 16);
      Pred := 0;
      for I in Got'Range loop
         Decode_I16 (D, DS, Buf, Pos, Pred, Back, Ok);
         Got (I) := Back;
         Pred := Back;
      end loop;
      Assert (Ok, "Decode I16 ok");
      Assert (Got = Sent, "I16 round-trip");
   end Check_I16_Round_Trip;

   procedure Check_I8_Round_Trip
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      type U8_8 is array (0 .. 7) of Unsigned_8;
      Sent : constant U8_8 :=
        [0, 1, 127, 128, 255, 10, 200, 55];
      Buf  : Byte_Buffer (0 .. 255) := [others => 0];
      Pos  : Natural := 0;
      Got  : U8_8 := [others => 0];
      ES   : Stream;
      DS   : Stream;
      E    : Integer_Codec;
      D    : Integer_Codec;
      Pred : Unsigned_8 := 0;
      Back : Unsigned_8 := 0;
      Ok   : Boolean := True;
   begin
      Init_Codec (E, 8);
      Encode_Init (ES);
      for I in Sent'Range loop
         Encode_I8 (E, ES, Buf, Pos, Pred, Sent (I), Ok);
         Pred := Sent (I);
      end loop;
      Finalize_Encode (ES, Buf, Pos, Ok);
      Assert (Ok, "Encode I8 ok");
      Pos := 0;
      Decode_Init (DS, Buf, Pos, Ok);
      Init_Codec (D, 8);
      Pred := 0;
      for I in Got'Range loop
         Decode_I8 (D, DS, Buf, Pos, Pred, Back, Ok);
         Got (I) := Back;
         Pred := Back;
      end loop;
      Assert (Ok, "Decode I8 ok");
      Assert (Got = Sent, "I8 round-trip");
   end Check_I8_Round_Trip;

   procedure Check_Truncated_Fails
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      Full : Byte_Buffer (0 .. 255) := [others => 0];
      Pos  : Natural := 0;
      ES   : Stream;
      E    : Integer_Codec;
      Ok   : Boolean := True;
   begin
      Init_Codec (E, 32);
      Encode_Init (ES);
      Encode_I32 (E, ES, Full, Pos, 0, 12_345_678, Ok);
      Assert (Ok, "Fixture encoded");
      declare
         DS    : Stream;
         D     : Integer_Codec;
         Back  : Integer_32 := 0;
         P2    : Natural := 0;
         Ok2   : Boolean := True;
      begin
         Decode_Init (DS, Full (0 .. 1), P2, Ok2);
         Init_Codec (D, 32);
         Decode_I32 (D, DS, Full (0 .. 1), P2, 0, Back, Ok2);
         Assert (not Ok2, "Short stream fails cleanly");
      end;
   end Check_Truncated_Fails;

   overriding procedure Register_Tests (T : in out Test) is
      use Registration;
   begin
      Register_Routine (T, Check_Diff_Sum'Access, "Diff/sum mapping");
      Register_Routine (T, Check_I32_Round_Trip'Access, "I32 round-trip");
      Register_Routine (T, Check_I16_Round_Trip'Access, "I16 round-trip");
      Register_Routine (T, Check_I8_Round_Trip'Access, "I8 round-trip");
      Register_Routine
        (T, Check_Truncated_Fails'Access, "Truncated stream");
   end Register_Tests;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      use AUnit.Test_Suites;
      Result : constant Access_Test_Suite := New_Suite;
      pragma Warnings (Off, "use of an anonymous access type allocator");
   begin
      Result.Add_Test (new Test);
      return Result;
   end Suite;

end Integer_Tests;
