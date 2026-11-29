with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases; use AUnit.Test_Cases;
with Las_Spot.Types; use Las_Spot.Types;
with Laz_Spot.Arithmetic; use Laz_Spot.Arithmetic;
with Laz_Spot.Byte_Item; use Laz_Spot.Byte_Item;

package body Byte_Item_Tests is

   overriding function Name (T : Test) return Message_String is
      pragma Unreferenced (T);
   begin
      return Format ("Byte item tests");
   end Name;

   procedure Check_Round_Trip
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      type Values_5 is array (0 .. 4) of Byte_Buffer (1 .. 3);
      First : constant Byte_Buffer (1 .. 3) := [10, 20, 30];
      Sent  : constant Values_5 :=
        [[11, 20, 30],
         [11, 250, 30],
         [200, 250, 5],
         [200, 250, 5],
         [0, 0, 0]];
      Buf   : Byte_Buffer (0 .. 255) := [others => 0];
      Pos   : Natural := 0;
      ES    : Stream;
      DS    : Stream;
      E     : Byte_Context (Count => 3);
      D     : Byte_Context (Count => 3);
      Back  : Byte_Buffer (1 .. 3) := [others => 0];
      Ok    : Boolean := True;
   begin
      Init_Context (E, First);
      Encode_Init (ES);
      for I in Sent'Range loop
         Encode_Next (E, ES, Buf, Pos, Sent (I), Ok);
      end loop;
      Finalize_Encode (ES, Buf, Pos, Ok);
      Assert (Ok, "Bytes encoded");
      Pos := 0;
      Decode_Init (DS, Buf, Pos, Ok);
      Init_Context (D, First);
      for I in Sent'Range loop
         Decode_Next (D, DS, Buf, Pos, Back, Ok);
         Assert (Back = Sent (I), "Bytes match");
      end loop;
      Assert (Ok, "Bytes decoded");
   end Check_Round_Trip;

   procedure Check_Single_Byte
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      First : constant Byte_Buffer (1 .. 1) := [1 => 255];
      Buf   : Byte_Buffer (0 .. 127) := [others => 0];
      Pos   : Natural := 0;
      ES    : Stream;
      DS    : Stream;
      E     : Byte_Context (Count => 1);
      D     : Byte_Context (Count => 1);
      Back  : Byte_Buffer (1 .. 1) := [others => 0];
      Next  : constant Byte_Buffer (1 .. 1) := [1 => 3];
      Ok    : Boolean := True;
   begin
      Init_Context (E, First);
      Encode_Init (ES);
      Encode_Next (E, ES, Buf, Pos, Next, Ok);
      Finalize_Encode (ES, Buf, Pos, Ok);
      Assert (Ok, "Single byte encoded");
      Pos := 0;
      Decode_Init (DS, Buf, Pos, Ok);
      Init_Context (D, First);
      Decode_Next (D, DS, Buf, Pos, Back, Ok);
      Assert (Ok, "Single byte decoded");
      Assert (Back = Next, "Wrap-around matches");
   end Check_Single_Byte;

   procedure Check_Truncated
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      First : constant Byte_Buffer (1 .. 2) := [7, 8];
      Next  : constant Byte_Buffer (1 .. 2) := [9, 10];
      Buf   : Byte_Buffer (0 .. 127) := [others => 0];
      Pos   : Natural := 0;
      ES    : Stream;
      E     : Byte_Context (Count => 2);
      Ok    : Boolean := True;
   begin
      Init_Context (E, First);
      Encode_Init (ES);
      Encode_Next (E, ES, Buf, Pos, Next, Ok);
      Encode_Next (E, ES, Buf, Pos, Next, Ok);
      Finalize_Encode (ES, Buf, Pos, Ok);
      Assert (Ok, "Fixture encoded");
      declare
         DS   : Stream;
         D    : Byte_Context (Count => 2);
         Back : Byte_Buffer (1 .. 2) := [others => 0];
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
      Register_Routine (T, Check_Round_Trip'Access, "Round-trip");
      Register_Routine (T, Check_Single_Byte'Access, "Single byte");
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

end Byte_Item_Tests;
