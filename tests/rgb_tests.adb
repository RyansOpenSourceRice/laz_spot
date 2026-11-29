with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases; use AUnit.Test_Cases;
with Interfaces; use Interfaces;
with Las_Spot.Types; use Las_Spot.Types;
with Laz_Spot.Arithmetic; use Laz_Spot.Arithmetic;
with Laz_Spot.Rgb; use Laz_Spot.Rgb;

package body Rgb_Tests is

   overriding function Name (T : Test) return Message_String is
      pragma Unreferenced (T);
   begin
      return Format ("RGB tests");
   end Name;

   function C (R, G, B : Unsigned_16) return Rgb_Triple is
   begin
      return (Red => R, Green => G, Blue => B);
   end C;

   procedure Round_Trip
     (First : Rgb_Triple; Sent : Rgb_Triple; Extra : Rgb_Triple)
   is
      type Points_4 is array (0 .. 3) of Rgb_Triple;
      Four : constant Points_4 := [Sent, Extra, Sent, First];
      Buf  : Byte_Buffer (0 .. 255) := [others => 0];
      Pos  : Natural := 0;
      ES   : Stream;
      DS   : Stream;
      E, D : Rgb_Context;
      Back : Rgb_Triple;
      Ok   : Boolean := True;
   begin
      Init_Context (E, First);
      Encode_Init (ES);
      for I in Four'Range loop
         Encode_Next (E, ES, Buf, Pos, Four (I), Ok);
      end loop;
      Finalize_Encode (ES, Buf, Pos, Ok);
      Assert (Ok, "Colors encoded");
      Pos := 0;
      Decode_Init (DS, Buf, Pos, Ok);
      Init_Context (D, First);
      for I in Four'Range loop
         Decode_Next (D, DS, Buf, Pos, Back, Ok);
         Assert (Back = Four (I), "Color matches");
      end loop;
      Assert (Ok, "Colors decoded");
   end Round_Trip;

   procedure Check_Gray
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
   begin
      Round_Trip
        (C (16#0100#, 16#0100#, 16#0100#),
         C (16#01FF#, 16#01FF#, 16#01FF#),
         C (16#0200#, 16#0200#, 16#0200#));
      Round_Trip
        (C (0, 0, 0), C (16#FFFF#, 16#FFFF#, 16#FFFF#),
         C (16#FF00#, 16#FF00#, 16#FF00#));
   end Check_Gray;

   procedure Check_Color
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
   begin
      --  Independent channels plus clamp corners: red jumps push
      --  green predictions against 0 and 255.
      Round_Trip
        (C (100, 250, 10), C (120, 255, 30), C (0, 0, 65_535));
      Round_Trip
        (C (100, 5, 300), C (80, 0, 290), C (81, 1, 291));
      Round_Trip
        (C (16#1234#, 16#5678#, 16#9ABC#),
         C (16#1244#, 16#5688#, 16#9ACC#),
         C (16#FFFF#, 0, 16#8000#));
   end Check_Color;

   procedure Check_Gray_Color_Mix
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
   begin
      Round_Trip
        (C (50, 50, 50), C (60, 70, 80), C (90, 90, 90));
      Round_Trip
        (C (60, 70, 80), C (60, 70, 80), C (61, 61, 61));
   end Check_Gray_Color_Mix;

   procedure Check_Truncated
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      First : constant Rgb_Triple := C (10, 20, 30);
      Buf   : Byte_Buffer (0 .. 255) := [others => 0];
      Pos   : Natural := 0;
      ES    : Stream;
      E     : Rgb_Context;
      Ok    : Boolean := True;
   begin
      Init_Context (E, First);
      Encode_Init (ES);
      Encode_Next (E, ES, Buf, Pos, C (200, 100, 50), Ok);
      Encode_Next (E, ES, Buf, Pos, C (201, 101, 51), Ok);
      Finalize_Encode (ES, Buf, Pos, Ok);
      Assert (Ok, "Fixture encoded");
      declare
         DS   : Stream;
         D    : Rgb_Context;
         Back : Rgb_Triple;
         P2   : Natural := 0;
         Ok2  : Boolean := True;
         Got  : Natural := 0;
      begin
         Init_Context (D, First);
         Decode_Init (DS, Buf (0 .. 5), P2, Ok2);
         while Ok2 and then Got < 3 loop
            Decode_Next (D, DS, Buf (0 .. 5), P2, Back, Ok2);
            Got := Got + 1;
         end loop;
         Assert (not Ok2, "Short stream fails cleanly");
      end;
   end Check_Truncated;

   overriding procedure Register_Tests (T : in out Test) is
      use Registration;
   begin
      Register_Routine (T, Check_Gray'Access, "Gray collapse");
      Register_Routine (T, Check_Color'Access, "Color correlation");
      Register_Routine (T, Check_Gray_Color_Mix'Access, "Gray/color");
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

end Rgb_Tests;
