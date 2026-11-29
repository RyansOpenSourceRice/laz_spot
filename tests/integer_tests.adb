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
      EB   : Corrector_Bank;
      EI   : Integer_Instance;
      DB   : Corrector_Bank;
      DI   : Integer_Instance;
      Pred : Integer_32 := 0;
      Back : Integer_32 := 0;
      Ok   : Boolean := True;
   begin
      Init_Bank (EB);
      Init_Instance (EI, 32);
      Encode_Init (ES);
      for I in Sent'Range loop
         Encode_I32 (EB, EI, ES, Buf, Pos, Pred, Sent (I), Ok);
         Pred := Sent (I);
      end loop;
      Finalize_Encode (ES, Buf, Pos, Ok);
      Assert (Ok, "Encode I32 ok");
      Len := Pos;
      Assert (Len < 200, "32-bit diffs compress small");
      Pos := 0;
      Decode_Init (DS, Buf, Pos, Ok);
      Init_Bank (DB);
      Init_Instance (DI, 32);
      Pred := 0;
      for I in Got'Range loop
         Decode_I32 (DB, DI, DS, Buf, Pos, Pred, Back, Ok);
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
      EB   : Corrector_Bank;
      EI   : Integer_Instance;
      DB   : Corrector_Bank;
      DI   : Integer_Instance;
      Pred : Unsigned_16 := 0;
      Back : Unsigned_16 := 0;
      Ok   : Boolean := True;
   begin
      Init_Bank (EB);
      Init_Instance (EI, 16);
      Encode_Init (ES);
      for I in Sent'Range loop
         Encode_I16 (EB, EI, ES, Buf, Pos, Pred, Sent (I), Ok);
         Pred := Sent (I);
      end loop;
      Finalize_Encode (ES, Buf, Pos, Ok);
      Assert (Ok, "Encode I16 ok");
      Pos := 0;
      Decode_Init (DS, Buf, Pos, Ok);
      Init_Bank (DB);
      Init_Instance (DI, 16);
      Pred := 0;
      for I in Got'Range loop
         Decode_I16 (DB, DI, DS, Buf, Pos, Pred, Back, Ok);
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
      EB   : Corrector_Bank;
      EI   : Integer_Instance;
      DB   : Corrector_Bank;
      DI   : Integer_Instance;
      Pred : Unsigned_8 := 0;
      Back : Unsigned_8 := 0;
      Ok   : Boolean := True;
   begin
      Init_Bank (EB);
      Init_Instance (EI, 8);
      Encode_Init (ES);
      for I in Sent'Range loop
         Encode_I8 (EB, EI, ES, Buf, Pos, Pred, Sent (I), Ok);
         Pred := Sent (I);
      end loop;
      Finalize_Encode (ES, Buf, Pos, Ok);
      Assert (Ok, "Encode I8 ok");
      Pos := 0;
      Decode_Init (DS, Buf, Pos, Ok);
      Init_Bank (DB);
      Init_Instance (DI, 8);
      Pred := 0;
      for I in Got'Range loop
         Decode_I8 (DB, DI, DS, Buf, Pos, Pred, Back, Ok);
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
      EB   : Corrector_Bank;
      EI   : Integer_Instance;
      Ok   : Boolean := True;
   begin
      Init_Bank (EB);
      Init_Instance (EI, 32);
      Encode_Init (ES);
      Encode_I32 (EB, EI, ES, Full, Pos, 0, 12_345_678, Ok);
      Assert (Ok, "Fixture encoded");
      declare
         DS    : Stream;
         DB    : Corrector_Bank;
         DI    : Integer_Instance;
         Back  : Integer_32 := 0;
         P2    : Natural := 0;
         Ok2   : Boolean := True;
      begin
         Decode_Init (DS, Full (0 .. 1), P2, Ok2);
         Init_Bank (DB);
         Init_Instance (DI, 32);
         Decode_I32 (DB, DI, DS, Full (0 .. 1), P2, 0, Back, Ok2);
         Assert (not Ok2, "Short stream fails cleanly");
      end;
   end Check_Truncated_Fails;

   --  R1 10.5.1: two instances share one bank (correctors), each with
   --  its own k distribution. Interleave values across instances,
   --  decode in the same order, both must match.
   procedure Check_Shared_Bank
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      Buf  : Byte_Buffer (0 .. 511) := [others => 0];
      Pos  : Natural := 0;
      ES   : Stream;
      DS   : Stream;
      EB   : Corrector_Bank;
      E1   : Integer_Instance;
      E2   : Integer_Instance;
      DB   : Corrector_Bank;
      D1   : Integer_Instance;
      D2   : Integer_Instance;
      Pred : Integer_32 := 0;
      Back : Integer_32 := 0;
      Ok   : Boolean := True;
      Got1 : Integer_32 := 0;
      Got2 : Integer_32 := 0;
   begin
      Init_Bank (EB);
      Init_Instance (E1, 32);
      Init_Instance (E2, 32);
      Encode_Init (ES);
      Encode_I32 (EB, E1, ES, Buf, Pos, Pred, 100, Ok);
      Pred := 100;
      Encode_I32 (EB, E2, ES, Buf, Pos, Pred, -50_000, Ok);
      Pred := -50_000;
      Encode_I32 (EB, E1, ES, Buf, Pos, Pred, 101, Ok);
      Pred := 101;
      Encode_I32 (EB, E2, ES, Buf, Pos, Pred, -50_001, Ok);
      Finalize_Encode (ES, Buf, Pos, Ok);
      Assert (Ok, "Shared-bank encode ok");
      Pos := 0;
      Decode_Init (DS, Buf, Pos, Ok);
      Init_Bank (DB);
      Init_Instance (D1, 32);
      Init_Instance (D2, 32);
      Pred := 0;
      Decode_I32 (DB, D1, DS, Buf, Pos, Pred, Back, Ok);
      Got1 := Back;
      Pred := Back;
      Decode_I32 (DB, D2, DS, Buf, Pos, Pred, Back, Ok);
      Got2 := Back;
      Pred := Back;
      Decode_I32 (DB, D1, DS, Buf, Pos, Pred, Back, Ok);
      Assert (Ok, "Shared-bank decode ok");
      Assert (Got1 = 100, "Instance 1 first value");
      Assert (Got2 = -50_000, "Instance 2 first value");
      Assert (Back = 101, "Instance 1 tracks own pred");
   end Check_Shared_Bank;

   overriding procedure Register_Tests (T : in out Test) is
      use Registration;
   begin
      Register_Routine (T, Check_Diff_Sum'Access, "Diff/sum mapping");
      Register_Routine (T, Check_I32_Round_Trip'Access, "I32 round-trip");
      Register_Routine (T, Check_I16_Round_Trip'Access, "I16 round-trip");
      Register_Routine (T, Check_I8_Round_Trip'Access, "I8 round-trip");
      Register_Routine
        (T, Check_Truncated_Fails'Access, "Truncated stream");
      Register_Routine
        (T, Check_Shared_Bank'Access, "Shared corrector bank");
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
