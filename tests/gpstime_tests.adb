with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases; use AUnit.Test_Cases;
with Ada.Unchecked_Conversion;
with Interfaces; use Interfaces;
with Las_Spot.Types; use Las_Spot.Types;
with Laz_Spot.Arithmetic; use Laz_Spot.Arithmetic;
with Laz_Spot.Gpstime; use Laz_Spot.Gpstime;

package body Gpstime_Tests is

   function To_Bits is new Ada.Unchecked_Conversion
     (IEEE_Float_64, Unsigned_64);
   function From_Bits is new Ada.Unchecked_Conversion
     (Unsigned_64, IEEE_Float_64);
   function To_Signed is new Ada.Unchecked_Conversion
     (Unsigned_64, Integer_64);
   function To_Unsigned is new Ada.Unchecked_Conversion
     (Integer_64, Unsigned_64);

   overriding function Name (T : Test) return Message_String is
      pragma Unreferenced (T);
   begin
      return Format ("GPSTime tests");
   end Name;

   --  Bit-exact ULP stepping for synthetic series.
   function Step (G : IEEE_Float_64; Ulps : Integer_64)
     return IEEE_Float_64
   is
   begin
      return From_Bits (To_Bits (G) + To_Unsigned (Ulps));
   end Step;

   function Ulps (G : IEEE_Float_64) return Integer_64 is
   begin
      return To_Signed (To_Bits (G));
   end Ulps;

   procedure Check_Monotonic
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      First : constant IEEE_Float_64 := 1_000_000.0;
      One   : constant IEEE_Float_64 := First + 0.001;
      Du    : constant Integer_64 := Ulps (One) - Ulps (First);
      Buf   : Byte_Buffer (0 .. 1023) := [others => 0];
      Pos   : Natural := 0;
      ES    : Stream;
      DS    : Stream;
      E, D  : Gpstime_Context;
      Back  : IEEE_Float_64 := 0.0;
      Ok    : Boolean := True;
   begin
      Assert (Du /= 0, "Step is nonzero");
      Init_Context (E, First);
      Encode_Init (ES);
      for I in 1 .. 20 loop
         Encode_Next (E, ES, Buf, Pos, Step (First, Integer_64 (I) * Du),
           Ok);
      end loop;
      Encode_Next (E, ES, Buf, Pos, Step (First, 20 * Du), Ok);
      Finalize_Encode (ES, Buf, Pos, Ok);
      Assert (Ok, "Series encoded");
      Assert (Pos < 120, "Arithmetic series compresses small");
      Pos := 0;
      Decode_Init (DS, Buf, Pos, Ok);
      Init_Context (D, First);
      for I in 1 .. 20 loop
         Decode_Next (D, DS, Buf, Pos, Back, Ok);
         Assert (Back = Step (First, Integer_64 (I) * Du),
           "Point matches");
      end loop;
      Decode_Next (D, DS, Buf, Pos, Back, Ok);
      Assert (Ok, "Repeat decodes");
      Assert (Back = Step (First, 20 * Du), "Repeat is identical");
   end Check_Monotonic;

   procedure Check_Mults_And_Stores
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      First : constant IEEE_Float_64 := 500_000.0;
      One   : constant IEEE_Float_64 := First + 0.00002;
      Du    : constant Integer_64 := Ulps (One) - Ulps (First);
      Far   : constant IEEE_Float_64 := 2_000_000.0;
      type Series_16 is array (0 .. 15) of IEEE_Float_64;
      Sent  : Series_16 := [others => 0.0];
      Cur   : IEEE_Float_64 := First;
      Buf   : Byte_Buffer (0 .. 1023) := [others => 0];
      Pos   : Natural := 0;
      ES    : Stream;
      DS    : Stream;
      E, D  : Gpstime_Context;
      Back  : IEEE_Float_64 := 0.0;
      Ok    : Boolean := True;
   begin
      --  ULP-exact gaps: mults 1/3/100/500, repeat 500s, negative
      --  mults, four case-0 adaptations, a full store, a repeat,
      --  and a small step on the new frame.
      declare
         Gaps : constant array (0 .. 13) of Integer_64 :=
           [Du, 3 * Du, 100 * Du, 500 * Du, 500 * Du, -(2 * Du),
            -(10 * Du), Du + 1, Du + 1, Du + 1, Du + 1,
            7 - (11 * Du + 4),
            0, Du];
      begin
         for I in Gaps'Range loop
            Cur := Step (Cur, Gaps (I));
            Sent (I) := Cur;
         end loop;
         --  Full store to a far epoch, a repeat, then a small step
         --  on the new frame.
         Cur := From_Bits (To_Bits (Far));
         Sent (14) := Cur;
         Cur := Step (Cur, 1_000);
         Sent (15) := Cur;
      end;
      Init_Context (E, First);
      Encode_Init (ES);
      for I in Sent'Range loop
         Encode_Next (E, ES, Buf, Pos, Sent (I), Ok);
      end loop;
      Finalize_Encode (ES, Buf, Pos, Ok);
      Assert (Ok, "Mixed series encoded");
      Pos := 0;
      Decode_Init (DS, Buf, Pos, Ok);
      Init_Context (D, First);
      for I in Sent'Range loop
         Decode_Next (D, DS, Buf, Pos, Back, Ok);
         Assert (Back = Sent (I), "Mixed point matches");
      end loop;
      Assert (Ok, "Mixed series decoded");
   end Check_Mults_And_Stores;

   procedure Check_Frame_Switch
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      First : constant IEEE_Float_64 := 1_000_000.0;
      A1    : constant IEEE_Float_64 := First + 0.001;
      Dua   : constant Integer_64 := Ulps (A1) - Ulps (First);
      A2    : constant IEEE_Float_64 := Step (First, 2 * Dua);
      Far   : constant IEEE_Float_64 := 2_000_000.0;
      B1    : constant IEEE_Float_64 := Far + 0.005;
      Dub   : constant Integer_64 := Ulps (B1) - Ulps (Far);
      B2    : constant IEEE_Float_64 := Step (Far, 2 * Dub);
      A3    : constant IEEE_Float_64 := Step (First, 3 * Dua);
      A4    : constant IEEE_Float_64 := Step (First, 4 * Dua);
      type Series_7 is array (0 .. 6) of IEEE_Float_64;
      Sent  : constant Series_7 := [A1, A2, Far, B1, B2, A3, A4];
      Buf   : Byte_Buffer (0 .. 1023) := [others => 0];
      Pos   : Natural := 0;
      ES    : Stream;
      DS    : Stream;
      E, D  : Gpstime_Context;
      Back  : IEEE_Float_64 := 0.0;
      Ok    : Boolean := True;
   begin
      Init_Context (E, First);
      Encode_Init (ES);
      for I in Sent'Range loop
         Encode_Next (E, ES, Buf, Pos, Sent (I), Ok);
      end loop;
      Finalize_Encode (ES, Buf, Pos, Ok);
      Assert (Ok, "Two-line series encoded");
      Pos := 0;
      Decode_Init (DS, Buf, Pos, Ok);
      Init_Context (D, First);
      for I in Sent'Range loop
         Decode_Next (D, DS, Buf, Pos, Back, Ok);
         Assert (Back = Sent (I), "Interleaved point matches");
      end loop;
      Assert (Ok, "Two-line series decoded");
   end Check_Frame_Switch;

   procedure Check_Zero_Delta_Repeat
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      First : constant IEEE_Float_64 := 123_456.0;
      Buf   : Byte_Buffer (0 .. 255) := [others => 0];
      Pos   : Natural := 0;
      ES    : Stream;
      DS    : Stream;
      E, D  : Gpstime_Context;
      Back  : IEEE_Float_64 := 0.0;
      Ok    : Boolean := True;
   begin
      Init_Context (E, First);
      Encode_Init (ES);
      Encode_Next (E, ES, Buf, Pos, First, Ok);
      Finalize_Encode (ES, Buf, Pos, Ok);
      Assert (Ok, "Repeat encoded");
      Pos := 0;
      Decode_Init (DS, Buf, Pos, Ok);
      Init_Context (D, First);
      Decode_Next (D, DS, Buf, Pos, Back, Ok);
      Assert (Ok, "Repeat decoded");
      Assert (Back = First, "Zero-delta repeat matches");
   end Check_Zero_Delta_Repeat;

   procedure Check_Truncated
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      First : constant IEEE_Float_64 := 1_000_000.0;
      Buf   : Byte_Buffer (0 .. 255) := [others => 0];
      Pos   : Natural := 0;
      ES    : Stream;
      E     : Gpstime_Context;
      Ok    : Boolean := True;
   begin
      Init_Context (E, First);
      Encode_Init (ES);
      Encode_Next (E, ES, Buf, Pos, First + 0.001, Ok);
      Encode_Next (E, ES, Buf, Pos, First + 0.002, Ok);
      Finalize_Encode (ES, Buf, Pos, Ok);
      Assert (Ok, "Fixture encoded");
      declare
         DS   : Stream;
         D    : Gpstime_Context;
         Back : IEEE_Float_64 := 0.0;
         P2   : Natural := 0;
         Ok2  : Boolean := True;
         Got  : Natural := 0;
      begin
         Init_Context (D, First);
         Decode_Init (DS, Buf (0 .. 7), P2, Ok2);
         while Ok2 and then Got < 3 loop
            Decode_Next (D, DS, Buf (0 .. 7), P2, Back, Ok2);
            Got := Got + 1;
         end loop;
         Assert (not Ok2, "Short stream fails cleanly");
      end;
   end Check_Truncated;

   overriding procedure Register_Tests (T : in out Test) is
      use Registration;
   begin
      Register_Routine (T, Check_Monotonic'Access, "Monotonic");
      Register_Routine
        (T, Check_Mults_And_Stores'Access, "Mults and stores");
      Register_Routine
        (T, Check_Frame_Switch'Access, "Frame switch");
      Register_Routine
        (T, Check_Zero_Delta_Repeat'Access, "Zero-delta repeat");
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

end Gpstime_Tests;
