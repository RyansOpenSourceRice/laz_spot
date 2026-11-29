with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases; use AUnit.Test_Cases;
with Interfaces; use Interfaces;
with Las_Spot.Types; use Las_Spot.Types;
with Laz_Spot.Arithmetic; use Laz_Spot.Arithmetic;

package body Arithmetic_Tests is

   overriding function Name (T : Test) return Message_String is
      pragma Unreferenced (T);
   begin
      return Format ("Arithmetic tests");
   end Name;

   procedure Check_Symbol_Round_Trip
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      type Nat_40 is array (0 .. 39) of Natural;
      Sent : constant Nat_40 :=        [0, 1, 2, 3, 4, 4, 3, 2, 1, 0,
         0, 0, 4, 1, 1, 2, 3, 0, 4, 2,
         3, 3, 3, 1, 0, 2, 4, 4, 0, 1,
         2, 0, 3, 1, 4, 2, 0, 3, 1, 4];
      Buf  : Byte_Buffer (0 .. 255) := [others => 0];
      Pos  : Natural := 0;
      Len  : Natural := 0;
      Got  : Nat_40 := [others => 0];
      ES   : Stream;
      DS   : Stream;
      E    : Symbol_Codec;
      D    : Symbol_Codec;
      Sym  : Natural;
      Ok   : Boolean := True;
   begin
      Encode_Init (ES);
      Init_Symbols (E, 5);
      for I in Sent'Range loop
         Encode_Symbol (E, ES, Buf, Pos, Sent (I), Ok);
      end loop;
      Finalize_Encode (ES, Buf, Pos, Ok);
      Assert (Ok, "Encode symbols ok");
      Assert (Pos > 4, "Stream produced bytes");
      Len := Pos;
      Pos := 0;
      Decode_Init (DS, Buf, Pos, Ok);
      Init_Symbols (D, 5);
      for I in Got'Range loop
         Decode_Symbol (D, DS, Buf, Pos, Sym, Ok);
         Got (I) := Sym;
      end loop;
      Assert (Ok, "Decode symbols ok");
      Assert (Got = Sent, "Symbols round-trip");
      declare
         Again : Byte_Buffer (0 .. 255) := [others => 0];
         P2    : Natural := 0;
         ES2   : Stream;
         E2    : Symbol_Codec;
         Ok2   : Boolean := True;
      begin
         Encode_Init (ES2);
         Init_Symbols (E2, 5);
         for I in Sent'Range loop
            Encode_Symbol (E2, ES2, Again, P2, Sent (I), Ok2);
         end loop;
         Finalize_Encode (ES2, Again, P2, Ok2);
         Assert (Ok2 and P2 = Len, "Deterministic length");
         Assert (Again (0 .. Len - 1) = Buf (0 .. Len - 1),
           "Deterministic bytes");
      end;
   end Check_Symbol_Round_Trip;

   procedure Check_Bit_Round_Trip
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      Sent : constant array (0 .. 63) of Boolean :=
        [True, False, False, True, True, True, False, False,
         True, True, True, True, False, False, False, False,
         True, False, True, False, True, False, True, False,
         False, False, False, False, False, False, False, False,
         True, True, True, True, True, True, True, True,
         False, True, False, True, False, True, False, True,
         True, False, True, True, False, False, True, False,
         False, True, True, False, True, False, False, True];
      Buf  : Byte_Buffer (0 .. 127) := [others => 0];
      Pos  : Natural := 0;
      ES   : Stream;
      DS   : Stream;
      E    : Bit_Codec;
      D    : Bit_Codec;
      Bit  : Boolean;
      Ok   : Boolean := True;
   begin
      Encode_Init (ES);
      Init_Bits (E);
      for I in Sent'Range loop
         Encode_Bit (E, ES, Buf, Pos, Sent (I), Ok);
      end loop;
      Finalize_Encode (ES, Buf, Pos, Ok);
      Assert (Ok, "Encode bits ok");
      Pos := 0;
      Decode_Init (DS, Buf, Pos, Ok);
      Init_Bits (D);
      for I in Sent'Range loop
         Decode_Bit (D, DS, Buf, Pos, Bit, Ok);
         Assert (Ok and then Bit = Sent (I), "Bits round-trip");
      end loop;
      Assert (Ok, "Decode bits ok");
   end Check_Bit_Round_Trip;

   procedure Check_Raw_Round_Trip
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      Buf : Byte_Buffer (0 .. 127) := [others => 0];
      Pos : Natural := 0;
      ES  : Stream;
      DS  : Stream;
      V5  : Unsigned_64;
      V17 : Unsigned_64;
      V33 : Unsigned_64;
      Ok  : Boolean := True;
   begin
      Encode_Init (ES);
      Write_Bits (ES, Buf, Pos, 5, 16#1B#, Ok);
      Write_Bits (ES, Buf, Pos, 17, 16#1_C2B4#, Ok);
      Write_Bits (ES, Buf, Pos, 33, 16#1_2345_6789#, Ok);
      Finalize_Encode (ES, Buf, Pos, Ok);
      Assert (Ok, "Encode raw ok");
      Pos := 0;
      Decode_Init (DS, Buf, Pos, Ok);
      Read_Bits (DS, Buf, Pos, 5, V5, Ok);
      Read_Bits (DS, Buf, Pos, 17, V17, Ok);
      Read_Bits (DS, Buf, Pos, 33, V33, Ok);
      Assert (Ok, "Decode raw ok");
      Assert (V5 = 16#1B#, "5-bit value kept");
      Assert (V17 = 16#1_C2B4#, "17-bit value kept");
      Assert (V33 = 16#1_2345_6789#, "33-bit value kept");
   end Check_Raw_Round_Trip;

   procedure Check_Truncated_Fails
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      Full : Byte_Buffer (0 .. 255) := [others => 0];
      Pos  : Natural := 0;
      ES   : Stream;
      E    : Symbol_Codec;
      Ok   : Boolean := True;
   begin
      Encode_Init (ES);
      Init_Symbols (E, 4);
      for I in 0 .. 19 loop
         Encode_Symbol (E, ES, Full, Pos, Natural (I mod 4), Ok);
      end loop;
      Finalize_Encode (ES, Full, Pos, Ok);
      Assert (Ok and Pos > 4, "Fixture encoded");
      declare
         DS   : Stream;
         D    : Symbol_Codec;
         Sym  : Natural;
         P2   : Natural := 0;
         Ok2  : Boolean := True;
      begin
         Decode_Init (DS, Full (0 .. 1), P2, Ok2);
         Init_Symbols (D, 4);
         Decode_Symbol (D, DS, Full (0 .. 1), P2, Sym, Ok2);
         Assert (not Ok2, "Two-byte stream fails cleanly");
      end;
      declare
         Tiny : Byte_Buffer (0 .. 2) := [others => 0];
         P3   : Natural := 0;
         ES3  : Stream;
         E3   : Symbol_Codec;
         Ok3  : Boolean := True;
      begin
         Encode_Init (ES3);
         Init_Symbols (E3, 4);
         for I in 0 .. 19 loop
            Encode_Symbol (E3, ES3, Tiny, P3, Natural (I mod 4), Ok3);
         end loop;
         Assert (not Ok3, "Tiny buffer fails cleanly");
      end;
   end Check_Truncated_Fails;

   overriding procedure Register_Tests (T : in out Test) is
      use Registration;
   begin
      Register_Routine
        (T, Check_Symbol_Round_Trip'Access, "Symbol round-trip");
      Register_Routine (T, Check_Bit_Round_Trip'Access, "Bit round-trip");
      Register_Routine (T, Check_Raw_Round_Trip'Access, "Raw round-trip");
      Register_Routine
        (T, Check_Truncated_Fails'Access, "Truncated streams");
   end Register_Tests;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      use AUnit.Test_Suites;
      Result : constant Access_Test_Suite := New_Suite;
      pragma Warnings (Off, "use of an anonymous access type allocator");
   begin
      Result.Add_Test (new Test);
      return Result;
   end Suite;

end Arithmetic_Tests;
