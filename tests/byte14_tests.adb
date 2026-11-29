with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases; use AUnit.Test_Cases;
with Las_Spot.Types; use Las_Spot.Types;
with Laz_Spot.Arithmetic; use Laz_Spot.Arithmetic;
with Laz_Spot.Byte14; use Laz_Spot.Byte14;

package body Byte14_Tests is

   overriding function Name (T : Test) return Message_String is
      pragma Unreferenced (T);
   begin
      return Format ("Byte14 tests");
   end Name;

   type Vals_Seq is array (Natural range <>) of Byte_Buffer (1 .. 2);
   type Ctx_Seq is array (Natural range <>) of Natural;

   procedure Check_Switches
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      First : constant Byte_Buffer (1 .. 2) := [10, 20];
      Vals  : constant Vals_Seq :=
        [[11, 20],
         [11, 250],
         [200, 250],
         [200, 251],
         [0, 0],
         [5, 5]];
      Cxs   : constant Ctx_Seq := [0, 0, 1, 1, 0, 3];
      Buf   : Byte_Buffer (0 .. 511) := [others => 0];
      Pos   : Natural := 0;
      ES    : Stream;
      DS    : Stream;
      E     : Byte14_Context (Count => 2);
      D     : Byte14_Context (Count => 2);
      Back  : Byte_Buffer (1 .. 2) := [others => 0];
      Ok    : Boolean := True;
   begin
      Init_Context (E, First);
      Encode_Init (ES);
      for I in Vals'Range loop
         Encode_Next (E, Cxs (I), ES, Buf, Pos, Vals (I), Ok);
      end loop;
      Finalize_Encode (ES, Buf, Pos, Ok);
      Assert (Ok, "Switched bytes encoded");
      Pos := 0;
      Decode_Init (DS, Buf, Pos, Ok);
      Init_Context (D, First);
      for I in Vals'Range loop
         Decode_Next (D, Cxs (I), DS, Buf, Pos, Back, Ok);
         Assert (Back = Vals (I), "Switched bytes match");
      end loop;
      Assert (Ok, "Switched bytes decoded");
   end Check_Switches;

   overriding procedure Register_Tests (T : in out Test) is
      use Registration;
   begin
      Register_Routine (T, Check_Switches'Access, "Switches");
   end Register_Tests;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      use AUnit.Test_Suites;
      Result : constant Access_Test_Suite := New_Suite;
      pragma Warnings (Off, "use of an anonymous access type allocator");
   begin
      Result.Add_Test (new Test);
      return Result;
   end Suite;

end Byte14_Tests;
