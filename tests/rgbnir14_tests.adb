with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases; use AUnit.Test_Cases;
with Interfaces; use Interfaces;
with Las_Spot.Types; use Las_Spot.Types;
with Laz_Spot.Arithmetic; use Laz_Spot.Arithmetic;
with Laz_Spot.Rgb; use Laz_Spot.Rgb;
with Laz_Spot.RgbNir14; use Laz_Spot.RgbNir14;

package body RgbNir14_Tests is

   overriding function Name (T : Test) return Message_String is
      pragma Unreferenced (T);
   begin
      return Format ("RGBNIR14 tests");
   end Name;

   type Triple_Seq is array (Natural range <>) of Rgb_Triple;
   type Nir_Seq is array (Natural range <>) of Unsigned_16;
   type Ctx_Seq is array (Natural range <>) of Natural;

   function C (R, G, B : Unsigned_16) return Rgb_Triple is
   begin
      return (Red => R, Green => G, Blue => B);
   end C;

   procedure Check_Switches
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      First_Rgb : constant Rgb_Triple := C (10, 10, 10);
      First_Nir : constant Unsigned_16 := 100;
      Vals  : constant Triple_Seq :=
        [C (11, 11, 11),
         C (20, 30, 40),
         C (21, 31, 41),
         C (100, 100, 100),
         C (200, 50, 60)];
      Nirs  : constant Nir_Seq := [101, 5000, 5001, 101, 60000];
      Cxs   : constant Ctx_Seq := [0, 0, 1, 2, 0];
      Buf_R : Byte_Buffer (0 .. 511) := [others => 0];
      Buf_N : Byte_Buffer (0 .. 255) := [others => 0];
      Pr, Pn : Natural := 0;
      ES_R, ES_N : Stream;
      DS_R, DS_N : Stream;
      E, D  : RgbNir14_Context;
      Back  : Rgb_Triple;
      Back_N : Unsigned_16 := 0;
      Ok    : Boolean := True;
   begin
      Init_Context (E, First_Rgb, First_Nir);
      Encode_Init (ES_R);
      Encode_Init (ES_N);
      for I in Vals'Range loop
         Encode_Next
           (E, Cxs (I), ES_R, ES_N, Buf_R, Buf_N, Pr, Pn, Vals (I),
            Nirs (I), Ok);
      end loop;
      Finalize_Encode (ES_R, Buf_R, Pr, Ok);
      Finalize_Encode (ES_N, Buf_N, Pn, Ok);
      Assert (Ok, "Switched layers encoded");
      Pr := 0;
      Pn := 0;
      Decode_Init (DS_R, Buf_R, Pr, Ok);
      Decode_Init (DS_N, Buf_N, Pn, Ok);
      Init_Context (D, First_Rgb, First_Nir);
      for I in Vals'Range loop
         Decode_Next
           (D, Cxs (I), DS_R, DS_N, Buf_R, Buf_N, Pr, Pn, Back,
            Back_N, Ok);
         Assert (Back = Vals (I), "Switched color matches");
         Assert (Back_N = Nirs (I), "Switched NIR matches");
      end loop;
      Assert (Ok, "Switched layers decoded");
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

end RgbNir14_Tests;
