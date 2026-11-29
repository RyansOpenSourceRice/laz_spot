with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases; use AUnit.Test_Cases;
with Interfaces; use Interfaces;
with Las_Spot.Types; use Las_Spot.Types;
with Laz_Spot.Arithmetic; use Laz_Spot.Arithmetic;
with Laz_Spot.Rgb; use Laz_Spot.Rgb;
with Laz_Spot.Rgb14; use Laz_Spot.Rgb14;

package body Rgb14_Tests is

   overriding function Name (T : Test) return Message_String is
      pragma Unreferenced (T);
   begin
      return Format ("RGB14 tests");
   end Name;

   type Triple_Seq is array (Natural range <>) of Rgb_Triple;
   type Ctx_Seq is array (Natural range <>) of Natural;

   function C (R, G, B : Unsigned_16) return Rgb_Triple is
   begin
      return (Red => R, Green => G, Blue => B);
   end C;

   procedure Check_Switches
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      First : constant Rgb_Triple := C (10, 10, 10);
      Vals  : constant Triple_Seq :=
        [C (11, 11, 11),
         C (20, 30, 40),
         C (21, 31, 41),
         C (100, 100, 100),
         C (200, 50, 60),
         C (201, 51, 61),
         C (12, 12, 12)];
      Cxs   : constant Ctx_Seq := [0, 0, 1, 1, 0, 2, 2];
      Buf   : Byte_Buffer (0 .. 511) := [others => 0];
      Pos   : Natural := 0;
      Got   : Triple_Seq (0 .. 6);
      ES    : Stream;
      DS    : Stream;
      E, D  : Rgb14_Context;
      Back  : Rgb_Triple;
      Ok    : Boolean := True;
   begin
      Init_Context (E, First);
      Encode_Init (ES);
      for I in Vals'Range loop
         Encode_Next (E, Cxs (I), ES, Buf, Pos, Vals (I), Ok);
      end loop;
      Finalize_Encode (ES, Buf, Pos, Ok);
      Assert (Ok, "Switched colors encoded");
      Pos := 0;
      Decode_Init (DS, Buf, Pos, Ok);
      Init_Context (D, First);
      for I in Got'Range loop
         Decode_Next (D, Cxs (I), DS, Buf, Pos, Back, Ok);
         Got (I) := Back;
      end loop;
      Assert (Ok, "Switched colors decoded");
      for I in Vals'Range loop
         Assert (Got (I) = Vals (I), "Switched color matches");
      end loop;
   end Check_Switches;

   procedure Check_Truncated
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      First : constant Rgb_Triple := C (1, 2, 3);
      Buf   : Byte_Buffer (0 .. 255) := [others => 0];
      Pos   : Natural := 0;
      ES    : Stream;
      E     : Rgb14_Context;
      Ok    : Boolean := True;
   begin
      Init_Context (E, First);
      Encode_Init (ES);
      Encode_Next (E, 1, ES, Buf, Pos, C (100, 100, 100), Ok);
      Encode_Next (E, 1, ES, Buf, Pos, C (101, 101, 101), Ok);
      Finalize_Encode (ES, Buf, Pos, Ok);
      Assert (Ok, "Fixture encoded");
      declare
         DS   : Stream;
         D    : Rgb14_Context;
         Back : Rgb_Triple;
         P2   : Natural := 0;
         Ok2  : Boolean := True;
         Got  : Natural := 0;
      begin
         Init_Context (D, First);
         Decode_Init (DS, Buf (0 .. 5), P2, Ok2);
         while Ok2 and then Got < 3 loop
            Decode_Next (D, 1, DS, Buf (0 .. 5), P2, Back, Ok2);
            Got := Got + 1;
         end loop;
         Assert (not Ok2, "Short stream fails cleanly");
      end;
   end Check_Truncated;

   overriding procedure Register_Tests (T : in out Test) is
      use Registration;
   begin
      Register_Routine (T, Check_Switches'Access, "Switches");
      Register_Routine (T, Check_Truncated'Access, "Truncated");
   end Register_Tests;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      use AUnit.Test_Suites;
      Result : constant Access_Test_Suite := New_Suite;
      pragma Warnings (Off, "use of an anonymous access type allocator");
   begin
      Result.Add_Test (new Test);
      return Result;
   end Suite;

end Rgb14_Tests;
