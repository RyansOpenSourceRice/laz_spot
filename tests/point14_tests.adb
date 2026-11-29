with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases; use AUnit.Test_Cases;
with Interfaces; use Interfaces;
with Las_Spot.Point_Format_6; use Las_Spot.Point_Format_6;
with Laz_Spot.Arithmetic; use Laz_Spot.Arithmetic;
with Laz_Spot.Point14; use Laz_Spot.Point14;

package body Point14_Tests is

   overriding function Name (T : Test) return Message_String is
      pragma Unreferenced (T);
   begin
      return Format ("Point14 tests");
   end Name;

   type Points is array (Natural range <>) of Point_6;

   function Mk
     (X, Y, Z : Integer_32; I : Unsigned_16; R, N : Unsigned_8;
      Cf : Unsigned_8; Ch : Unsigned_8; Sd, Eg : Boolean;
      Cl : Unsigned_8; Ud : Unsigned_8; Sa : Integer_16;
      Src : Unsigned_16; G : IEEE_Float_64) return Point_6
   is
   begin
      return
        (X => X, Y => Y, Z => Z, Intensity => I,
         Returns => Compose_Returns (R, N),
         Flags => Compose_Flags (Cf, Ch, Sd, Eg),
         Classification => Cl, User_Data => Ud, Scan_Angle => Sa,
         Source_Id => Src, Gps_Time => G);
   end Mk;

   procedure Encode_All
     (First : Point_6; Sent : Points; Eb : in out Layer_Buffers;
      Ok : in out Boolean)
   is
      Se : Stream_Array_9;
      Qe : Layer_Positions := [others => 0];
      E  : Point14_Context;
   begin
      Init_Context (E, First);
      for I in 1 .. 9 loop
         Encode_Init (Se (I));
      end loop;
      for I in Sent'Range loop
         Encode_Point (E, Se, Eb, Qe, Sent (I), Ok);
         exit when not Ok;
      end loop;
      Finalize_Encode (Se (1), Eb.B1, Qe (1), Ok);
      Finalize_Encode (Se (2), Eb.B2, Qe (2), Ok);
      Finalize_Encode (Se (3), Eb.B3, Qe (3), Ok);
      Finalize_Encode (Se (4), Eb.B4, Qe (4), Ok);
      Finalize_Encode (Se (5), Eb.B5, Qe (5), Ok);
      Finalize_Encode (Se (6), Eb.B6, Qe (6), Ok);
      Finalize_Encode (Se (7), Eb.B7, Qe (7), Ok);
      Finalize_Encode (Se (8), Eb.B8, Qe (8), Ok);
      Finalize_Encode (Se (9), Eb.B9, Qe (9), Ok);
   end Encode_All;

   procedure Decode_All
     (First : Point_6; Present : Layer_Set; Db : Layer_Buffers;
      Got : out Points; Ok : in out Boolean)
   is
      Sd : Stream_Array_9;
      Qd : Layer_Positions := [others => 0];
      D  : Point14_Context;
      Back : Point_6;
   begin
      for I in Got'Range loop
         Got (I) := First;
      end loop;
      Init_Context (D, First);
      Decode_Init (Sd (1), Db.B1, Qd (1), Ok);
      Decode_Init (Sd (2), Db.B2, Qd (2), Ok);
      Decode_Init (Sd (3), Db.B3, Qd (3), Ok);
      Decode_Init (Sd (4), Db.B4, Qd (4), Ok);
      Decode_Init (Sd (5), Db.B5, Qd (5), Ok);
      Decode_Init (Sd (6), Db.B6, Qd (6), Ok);
      Decode_Init (Sd (7), Db.B7, Qd (7), Ok);
      Decode_Init (Sd (8), Db.B8, Qd (8), Ok);
      Decode_Init (Sd (9), Db.B9, Qd (9), Ok);
      if not Ok then
         return;
      end if;
      for I in Got'Range loop
         Decode_Point (D, Sd, Db, Qd, Present, First, Back, Ok);
         exit when not Ok;
         Got (I) := Back;
      end loop;
   end Decode_All;

   procedure Check_Maps
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
   begin
      Assert (Return_Map_6 (1) (1) = 0, "m single return");
      Assert (Return_Map_6 (0) (0) = 0, "m edge combo");
      Assert (Return_Map_6 (3) (2) = 4, "m last of three");
      Assert (Return_Lvl_8 (2) (1) = 1, "l first of two");
      Assert (Return_Lvl_8 (0) (7) = 7, "l edge combo");
      Assert (Cpr_Of (1, 1) = 3, "cpr single");
      Assert (Cpr_Of (1, 3) = 2, "cpr first");
      Assert (Cpr_Of (3, 3) = 1, "cpr last");
      Assert (Cpr_Of (2, 3) = 0, "cpr intermediate");
   end Check_Maps;

   procedure Check_Single_Context
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      First : constant Point_6 :=
        Mk (0, 0, 1000, 100, 1, 1, 0, 0, False, False, 2, 0, 0, 0,
          1_000_000.0);
      Sent  : constant Points (0 .. 5) :=
        [Mk (1000, -2000, 1005, 100, 1, 1, 0, 0, False, False, 2,
           0, 100, 0, 1_000_000.0 + 0.001),
         Mk (2500, -1500, 980, 150, 1, 2, 0, 0, False, False, 5,
           7, 100, 3, 1_000_000.0 + 0.003),
         Mk (1000, -4000, 900, 250, 2, 2, 3, 0, True, True, 5, 7,
           -200, 3, 1_000_000.0 + 0.003),
         Mk (5000, 6000, -100, 0, 3, 3, 0, 0, False, False, 1, 0,
           0, 0, 1_000_000.0 + 0.010),
         Mk (4900, 6100, -90, 10, 1, 1, 0, 0, False, False, 1, 0,
           0, 0, 1_000_000.0 + 0.011),
         Mk (100_000, -200_000, 50_000, 65_535, 1, 1, 15, 0, True,
           True, 2, 255, 30_000, 65_535,
           1_000_000.0 + 0.020)];
      Eb    : Layer_Buffers (1023, 511, 127, 127, 255, 127, 127,
        127, 511);
      Db    : Layer_Buffers (1023, 511, 127, 127, 255, 127, 127,
        127, 511);
      Got   : Points (0 .. 5);
      Full_Set : constant Layer_Set := [others => True];
      Ok    : Boolean := True;
   begin
      Encode_All (First, Sent, Eb, Ok);
      Assert (Ok, "Chunk encoded");
      Db := Eb;
      Decode_All (First, Full_Set, Db, Got, Ok);
      Assert (Ok, "Chunk decoded");
      for I in Sent'Range loop
         Assert (Got (I) = Sent (I), "Point matches");
      end loop;
   end Check_Single_Context;

   procedure Check_Switch
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      First : constant Point_6 :=
        Mk (0, 0, 0, 10, 1, 1, 0, 0, False, False, 1, 0, 0, 0,
          2_000_000.0);
      Sent  : constant Points (0 .. 4) :=
        [Mk (100, 100, 10, 11, 1, 1, 0, 0, False, False, 1, 0, 10,
           0, 2_000_000.0 + 0.001),
         Mk (200, 300, 20, 12, 1, 1, 0, 1, False, False, 3, 1, 20,
           1, 3_000_000.0),
         Mk (250, 350, 25, 13, 1, 2, 1, 1, True, False, 3, 1, 20,
           1, 3_000_000.0 + 0.002),
         Mk (150, 150, 15, 14, 1, 1, 0, 0, False, True, 1, 2, 30,
           2, 2_000_000.0 + 0.002),
         Mk (10, 20, 5, 15, 1, 1, 0, 2, False, False, 4, 3, 40,
           3, 4_000_000.0)];
      Eb    : Layer_Buffers (1023, 511, 127, 127, 255, 127, 127,
        127, 511);
      Db    : Layer_Buffers (1023, 511, 127, 127, 255, 127, 127,
        127, 511);
      Got   : Points (0 .. 4);
      Full_Set : constant Layer_Set := [others => True];
      Ok    : Boolean := True;
   begin
      Encode_All (First, Sent, Eb, Ok);
      Assert (Ok, "Switched chunk encoded");
      Db := Eb;
      Decode_All (First, Full_Set, Db, Got, Ok);
      Assert (Ok, "Switched chunk decoded");
      for I in Sent'Range loop
         Assert (Got (I) = Sent (I), "Switched point matches");
      end loop;
   end Check_Switch;

   procedure Check_Absent_Layers
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      First : constant Point_6 :=
        Mk (7, 8, 9, 70, 1, 1, 5, 0, False, False, 6, 7, 800, 8,
          5_000_000.0);
      Sent  : constant Points (0 .. 2) :=
        [Mk (107, 108, 109, 70, 1, 1, 5, 0, False, False, 6, 7,
           800, 8, 5_000_000.0),
         Mk (207, 208, 209, 70, 2, 2, 5, 0, False, False, 6, 7,
           800, 8, 5_000_000.0),
         Mk (307, 308, 309, 70, 1, 1, 5, 0, False, False, 6, 7,
           800, 8, 5_000_000.0)];
      Eb    : Layer_Buffers (1023, 511, 127, 127, 255, 127, 127,
        127, 511);
      Db    : Layer_Buffers (1023, 511, 127, 127, 255, 127, 127,
        127, 511);
      Got   : Points (0 .. 2);
      Sparse_Set : constant Layer_Set :=
        [True, True, True, False, False, False, False, False,
         False];
      Ok    : Boolean := True;
   begin
      Encode_All (First, Sent, Eb, Ok);
      Assert (Ok, "Sparse chunk encoded");
      Db := Eb;
      Decode_All (First, Sparse_Set, Db, Got, Ok);
      Assert (Ok, "Sparse chunk decoded");
      for I in Sent'Range loop
         Assert (Got (I) = Sent (I), "Sparse point matches");
      end loop;
   end Check_Absent_Layers;

   procedure Check_Truncated
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      First : constant Point_6 :=
        Mk (0, 0, 0, 10, 1, 1, 0, 0, False, False, 1, 0, 0, 0,
          2_000_000.0);
      Sent  : constant Points (0 .. 1) :=
        [Mk (100, 100, 10, 11, 1, 1, 0, 0, False, False, 1, 0, 10,
           0, 2_000_000.0 + 0.001),
         Mk (200, 200, 20, 12, 1, 1, 0, 0, False, False, 1, 0, 20,
           0, 2_000_000.0 + 0.002)];
      Eb    : Layer_Buffers (1023, 511, 127, 127, 255, 127, 127,
        127, 511);
      Tiny  : Layer_Buffers (9, 0, 0, 0, 0, 0, 0, 0, 0);
      Sparse_Set  : constant Layer_Set := [True, False, False, False,
        False, False, False, False, False];
      Ok    : Boolean := True;
   begin
      Encode_All (First, Sent, Eb, Ok);
      Assert (Ok, "Fixture encoded");
      for I in 0 .. 9 loop
         Tiny.B1 (I) := Eb.B1 (I);
      end loop;
      declare
         Sd : Stream_Array_9;
         Qd : Layer_Positions := [others => 0];
         D  : Point14_Context;
         Gd : Points (0 .. 1);
         Ok2 : Boolean := True;
      begin
         Init_Context (D, First);
         Decode_Init (Sd (1), Tiny.B1, Qd (1), Ok2);
         for I in Gd'Range loop
            exit when not Ok2;
            Decode_Point (D, Sd, Tiny, Qd, Sparse_Set, First, Gd (I),
              Ok2);
         end loop;
         Assert (not Ok2, "Short stream fails cleanly");
      end;
   end Check_Truncated;

   overriding procedure Register_Tests (T : in out Test) is
      use Registration;
   begin
      Register_Routine (T, Check_Maps'Access, "Maps");
      Register_Routine
        (T, Check_Single_Context'Access, "Single context");
      Register_Routine (T, Check_Switch'Access, "Switch");
      Register_Routine
        (T, Check_Absent_Layers'Access, "Absent layers");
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

end Point14_Tests;
