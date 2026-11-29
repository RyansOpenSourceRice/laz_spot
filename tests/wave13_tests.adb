with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases; use AUnit.Test_Cases;
with Interfaces; use Interfaces;
with Las_Spot.Types; use Las_Spot.Types;
with Las_Spot.Wave_Packet; use Las_Spot.Wave_Packet;
with Laz_Spot.Arithmetic; use Laz_Spot.Arithmetic;
with Laz_Spot.Wave13; use Laz_Spot.Wave13;

package body Wave13_Tests is

   overriding function Name (T : Test) return Message_String is
      pragma Unreferenced (T);
   begin
      return Format ("Wavepacket13 tests");
   end Name;

   function W
     (Desc : Unsigned_8; Off : Unsigned_64; Size : Unsigned_32;
      Loc, X, Y, Z : IEEE_Float_32) return Packet
   is
   begin
      return
        (Descriptor => Desc, Data_Offset => Off, Data_Size => Size,
         Location => Loc, Dx => X, Dy => Y, Dz => Z);
   end W;

   procedure Check_Offset_Types
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      type Points_6 is array (0 .. 5) of Packet;
      First : constant Packet := W (1, 1_000, 60, 0.0, 0.0, 0.0, 0.0);
      Sent  : constant Points_6 :=
        [W (1, 1_000, 60, 0.0, 0.0, 0.0, 0.0),
         W (1, 1_060, 60, 0.5, 0.1, 0.0, 0.0),
         W (2, 1_065, 64, 0.5, 0.1, 0.2, 0.0),
         W (2, 5_000_000_000, 64, 1.5, 0.1, 0.2, 0.3),
         W (0, 5_000_000_000, 64, 1.5, 0.1, 0.2, 0.3),
         W (0, 5_000_000_064, 64, 1.5, 0.1, 0.2, 0.3)];
      Buf   : Byte_Buffer (0 .. 511) := [others => 0];
      Pos   : Natural := 0;
      ES    : Stream;
      DS    : Stream;
      E, D  : Wave13_Context;
      Back  : Packet;
      Ok    : Boolean := True;
   begin
      Init_Context (E, First);
      Encode_Init (ES);
      for I in Sent'Range loop
         Encode_Next (E, ES, Buf, Pos, Sent (I), Ok);
      end loop;
      Finalize_Encode (ES, Buf, Pos, Ok);
      Assert (Ok, "Packets encoded");
      Pos := 0;
      Decode_Init (DS, Buf, Pos, Ok);
      Init_Context (D, First);
      for I in Sent'Range loop
         Decode_Next (D, DS, Buf, Pos, Back, Ok);
         Assert (Back = Sent (I), "Packet matches");
      end loop;
      Assert (Ok, "Packets decoded");
   end Check_Offset_Types;

   procedure Check_Truncated
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      First : constant Packet := W (1, 0, 10, 0.0, 0.0, 0.0, 0.0);
      Buf   : Byte_Buffer (0 .. 255) := [others => 0];
      Pos   : Natural := 0;
      ES    : Stream;
      E     : Wave13_Context;
      Ok    : Boolean := True;
   begin
      Init_Context (E, First);
      Encode_Init (ES);
      Encode_Next
        (E, ES, Buf, Pos, W (3, 999, 12, 1.0, 2.0, 3.0, 4.0), Ok);
      Encode_Next
        (E, ES, Buf, Pos, W (3, 999, 12, 1.0, 2.0, 3.0, 4.0), Ok);
      Finalize_Encode (ES, Buf, Pos, Ok);
      Assert (Ok, "Fixture encoded");
      declare
         DS   : Stream;
         D    : Wave13_Context;
         Back : Packet;
         P2   : Natural := 0;
         Ok2  : Boolean := True;
         Got  : Natural := 0;
      begin
         Init_Context (D, First);
         Decode_Init (DS, Buf (0 .. 9), P2, Ok2);
         while Ok2 and then Got < 3 loop
            Decode_Next (D, DS, Buf (0 .. 9), P2, Back, Ok2);
            Got := Got + 1;
         end loop;
         Assert (not Ok2, "Short stream fails cleanly");
      end;
   end Check_Truncated;

   overriding procedure Register_Tests (T : in out Test) is
      use Registration;
   begin
      Register_Routine
        (T, Check_Offset_Types'Access, "Offset types");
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

end Wave13_Tests;
