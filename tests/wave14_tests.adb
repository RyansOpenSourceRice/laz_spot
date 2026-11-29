with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases; use AUnit.Test_Cases;
with Interfaces; use Interfaces;
with Las_Spot.Types; use Las_Spot.Types;
with Las_Spot.Wave_Packet; use Las_Spot.Wave_Packet;
with Laz_Spot.Arithmetic; use Laz_Spot.Arithmetic;
with Laz_Spot.Wave14; use Laz_Spot.Wave14;

package body Wave14_Tests is

   overriding function Name (T : Test) return Message_String is
      pragma Unreferenced (T);
   begin
      return Format ("Wavepacket14 tests");
   end Name;

   type Packet_Seq is array (Natural range <>) of Packet;
   type Ctx_Seq is array (Natural range <>) of Natural;

   function W
     (Desc : Unsigned_8; Off : Unsigned_64; Size : Unsigned_32;
      Loc, X, Y, Z : IEEE_Float_32) return Packet
   is
   begin
      return
        (Descriptor => Desc, Data_Offset => Off, Data_Size => Size,
         Location => Loc, Dx => X, Dy => Y, Dz => Z);
   end W;

   procedure Check_Switches
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      First : constant Packet := W (1, 1_000, 60, 0.0, 0.0, 0.0, 0.0);
      Vals  : constant Packet_Seq :=
        [W (1, 1_000, 60, 0.0, 0.0, 0.0, 0.0),
         W (1, 1_060, 60, 0.5, 0.1, 0.0, 0.0),
         W (2, 2_000, 64, 0.5, 0.1, 0.2, 0.0),
         W (2, 2_064, 64, 1.5, 0.1, 0.2, 0.3),
         W (3, 1_065, 60, 2.5, 0.2, 0.2, 0.3),
         W (3, 9_000_000_000, 70, 2.5, 0.2, 0.2, 0.4)];
      Cxs   : constant Ctx_Seq := [0, 0, 1, 1, 0, 3];
      Buf   : Byte_Buffer (0 .. 511) := [others => 0];
      Pos   : Natural := 0;
      ES    : Stream;
      DS    : Stream;
      E, D  : Wave14_Context;
      Back  : Packet;
      Ok    : Boolean := True;
   begin
      Init_Context (E, First);
      Encode_Init (ES);
      for I in Vals'Range loop
         Encode_Next (E, Cxs (I), ES, Buf, Pos, Vals (I), Ok);
      end loop;
      Finalize_Encode (ES, Buf, Pos, Ok);
      Assert (Ok, "Switched packets encoded");
      Pos := 0;
      Decode_Init (DS, Buf, Pos, Ok);
      Init_Context (D, First);
      for I in Vals'Range loop
         Decode_Next (D, Cxs (I), DS, Buf, Pos, Back, Ok);
         Assert (Back = Vals (I), "Switched packet matches");
      end loop;
      Assert (Ok, "Switched packets decoded");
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

end Wave14_Tests;
