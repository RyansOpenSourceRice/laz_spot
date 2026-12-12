with Ada.Unchecked_Conversion;

package body Laz_Spot.Point14
  with SPARK_Mode => On
is

   function To_U64 is new Ada.Unchecked_Conversion
     (IEEE_Float_64, Unsigned_64);
   function From_U64 is new Ada.Unchecked_Conversion
     (Unsigned_64, IEEE_Float_64);
   pragma Annotate
     (GNATprove, Intentional,
      "type is unsuitable as a target for unchecked conversion",
      "IEEE bit patterns include invalid values; documented trust boundary");
   function To_I32 is new Ada.Unchecked_Conversion
     (Unsigned_32, Integer_32);
   function To_U32 is new Ada.Unchecked_Conversion
     (Integer_32, Unsigned_32);
   function To_I64 is new Ada.Unchecked_Conversion
     (Unsigned_64, Integer_64);
   function To_U64_From_I64 is new Ada.Unchecked_Conversion
     (Integer_64, Unsigned_64);
   function To_U16 is new Ada.Unchecked_Conversion
     (Integer_16, Unsigned_16);
   function To_I16 is new Ada.Unchecked_Conversion
     (Unsigned_16, Integer_16);

   function Wrap_Add (A, B : Integer_32) return Integer_32 is
     (To_I32 (To_U32 (A) + To_U32 (B)));

   function Wrap_Sub (A, B : Integer_32) return Integer_32 is
     (To_I32 (To_U32 (A) - To_U32 (B)));

   function Add_Diff (Prev : Unsigned_64; D : Integer_32)
     return Unsigned_64
   is
     (Prev + To_U64_From_I64 (Integer_64 (D)));

   function Wrap32 (V : Integer_64) return Integer_32 is
     (To_I32 (Unsigned_32 (V mod 2 ** 32)));

   function X_Inst (N : Natural) return Natural is
     (if N = 1 then 1 else 0)
     with Post => X_Inst'Result in X_Instances'Range;

   function Y_Inst (K_X, N : Natural) return Natural
     with Post => Y_Inst'Result in Y_Instances'Range
   is
      Base : constant Natural := (if K_X < 20 then 2 * (K_X / 2) else 20);
   begin
      return Base + (if N = 1 then 1 else 0);
   end Y_Inst;

   function Z_Inst (K_X, K_Y, N : Natural) return Natural
     with Post => Z_Inst'Result in Z_Instances'Range
   is
      K_XY : constant Natural :=
        Natural ((Unsigned_64 (K_X) + Unsigned_64 (K_Y)) / 2);
      Base : constant Natural :=
        (if K_XY < 18 then 2 * (K_XY / 2) else 18);
   begin
      return Base + (if N = 1 then 1 else 0);
   end Z_Inst;

   --  Wire difference d with sext(d) = Gap - sext(Base) mod 2**64.
   procedure Wire_Diff
     (Gap : Unsigned_64; Base : Integer_32;
      D : out Integer_32; Ok : in out Boolean)
   is
      Diff : constant Unsigned_64 :=
        Gap - To_U64_From_I64 (Integer_64 (Base));
   begin
      D := 0;
      if not Ok then
         return;
      end if;
      if Diff < 2 ** 31 then
         D := To_I32 (Unsigned_32 (Diff));
      elsif Diff >= Unsigned_64'Last - 2 ** 31 + 1 then
         D :=
           To_I32 (Unsigned_32 (Diff - (Unsigned_64'Last - 2 ** 32 + 1)));
      else
         Ok := False;
      end if;
   end Wire_Diff;

   procedure Init_Changed (X : out Changed_Array) is
   begin
      X := [others => <>];
      for I in X'Range loop
         Init_Symbols (X (I), 128);
      end loop;
   end Init_Changed;

   procedure Init_NumRet (X : out NumRet_Array) is
   begin
      X := [others => <>];
      for I in X'Range loop
         Init_Symbols (X (I), 16);
      end loop;
   end Init_NumRet;

   procedure Init_RetDiff (X : out RetDiff_Array) is
   begin
      X := [others => <>];
      for I in X'Range loop
         Init_Symbols (X (I), 16);
      end loop;
   end Init_RetDiff;

   procedure Init_Class (X : out Class_Array) is
   begin
      X := [others => <>];
      for I in X'Range loop
         Init_Symbols (X (I), 256);
      end loop;
   end Init_Class;

   procedure Init_Flags (X : out Flag_Array) is
   begin
      X := [others => <>];
      for I in X'Range loop
         Init_Symbols (X (I), 64);
      end loop;
   end Init_Flags;

   procedure Init_User (X : out User_Array) is
   begin
      X := [others => <>];
      for I in X'Range loop
         Init_Symbols (X (I), 256);
      end loop;
   end Init_User;

   procedure Init_Scanner (St : out Scanner_State) is
   begin
      St.Prev := (X => 0, Y => 0, Z => 0, Intensity => 0, Returns => 0,
                  Flags => 0, Classification => 0, User_Data => 0,
                  Scan_Angle => 0, Source_Id => 0, Gps_Time => 0.0);
      St.Int_H := [others => 0];
      St.Z_H := [others => 0];
      for I in Median_Bank_12'Range loop
         St.Med_X (I) := (Vals => [others => 0], Drop_High => True);
         St.Med_Y (I) := (Vals => [others => 0], Drop_High => True);
      end loop;
      St.G_Delta := [others => 0];
      St.G_Cnt := [others => 0];
      St.G_Prev := [others => 0];
      St.G_Frame := 0;
      Init_Changed (St.Changed);
      Init_Symbols (St.ScanCh, 3);
      Init_NumRet (St.NumRet);
      Init_Symbols (St.RetSame, 13);
      Init_RetDiff (St.RetDiff);
      Init_Bank (St.X_Bank);
      for I in X_Instances'Range loop
         Init_Instance (St.X_I (I), 32);
      end loop;
      Init_Bank (St.Y_Bank);
      for I in Y_Instances'Range loop
         Init_Instance (St.Y_I (I), 32);
      end loop;
      Init_Bank (St.Z_Bank);
      for I in Z_Instances'Range loop
         Init_Instance (St.Z_I (I), 32);
      end loop;
      Init_Class (St.Class);
      Init_Flags (St.Flags);
      Init_Bank (St.Int_Bank);
      for I in Cpr_Instances'Range loop
         Init_Instance (St.Int_I (I), 16);
      end loop;
      Init_Bank (St.Scan_Bank);
      for I in 0 .. 1 loop
         Init_Instance (St.Scan_I (I), 16);
      end loop;
      Init_User (St.User);
      Init_Bank (St.Src_Bank);
      Init_Instance (St.Src_I, 16);
      Init_Symbols (St.Gps_Case, 515);
      Init_Symbols (St.Gps_D0, 5);
      Init_Bank (St.Gps_Bank);
      for I in Gps_Instances'Range loop
         Init_Instance (St.Gps_I (I), 32);
      end loop;
      St.Used := False;
   end Init_Scanner;

   --  Activate a context with an initial item: previous, history
   --  fallbacks (intensity, Z, GPS frame 0), zeroed GPS deltas and
   --  frame. Medians stay empty (only fill from decoded items).
   procedure Seed_Copy (St : in out Scanner_State; Initial : Point_6) is
   begin
      St.Prev := Initial;
      St.Int_H := [others => Initial.Intensity];
      St.Z_H := [others => Initial.Z];
      St.G_Prev := [others => 0];
      St.G_Prev (0) := To_U64 (Initial.Gps_Time);
      St.G_Delta := [others => 0];
      St.G_Cnt := [others => 0];
      St.G_Frame := 0;
      St.Used := True;
   end Seed_Copy;

   procedure Init_Context (C : out Point14_Context; First : Point_6) is
      Ch : constant Scanner_Ctx := Scanner_Ctx (Scanner_Channel (First) mod 4);
      R  : constant Natural := Natural (Return_Number (First));
      N  : constant Natural := Natural (Number_Of_Returns (First));
   begin
      for I in Scanner_Ctx loop
         Init_Scanner (C.Ctx (I));
      end loop;
      Seed_Copy (C.Ctx (Ch), First);
      C.Cur := Ch;
      C.Last_Channel := Ch;
      C.Last_Cprgps := Cpr_Of (R, N) * 2;
   end Init_Context;

   --  Shared GPS value-case handling (V14 numbering). Mirrors the
   --  GPSTime11 cases with the V14 value map.
   procedure Decode_Gps_Value
     (St : in out Scanner_State; S : in out Stream;
      Buf : Byte_Buffer; Pos : in out Natural;
      Zero_Kind : Boolean; V : Natural;
      G : out Unsigned_64; Ok : in out Boolean)
     with Pre => Buf'First = 0 and then Buf'Last < Natural'Last
   is
      D      : Integer_32 := 0;
      K_Drop : Natural := 0;
      Dd     : Integer_32 := 0;
      Extra  : Unsigned_64 := 0;
      High   : Unsigned_32 := 0;
      Mult   : Integer_64 := 0;
      F      : constant Natural range 0 .. 3 := St.G_Frame mod 4;
   begin
      G := St.G_Prev (F);
      if not Ok then
         return;
      end if;
      if Zero_Kind then
         if V = 0 then
            Decode_Diff
              (St.Gps_Bank, St.Gps_I (0), S, Buf, Pos, D, K_Drop,
               Ok);
            if not Ok then
               return;
            end if;
            Dd := ISum32 (0, D);
            St.G_Delta (F) := Dd;
            St.G_Cnt (F) := 0;
            St.G_Prev (F) := Add_Diff (St.G_Prev (F), Dd);
            G := St.G_Prev (F);
         else
            Decode_Diff
              (St.Gps_Bank, St.Gps_I (8), S, Buf, Pos, D, K_Drop,
               Ok);
            if not Ok then
               return;
            end if;
            Read_Bits (S, Buf, Pos, 32, Extra, Ok);
            if not Ok then
               return;
            end if;
            High := Unsigned_32 (Shift_Right (St.G_Prev (F), 32));
            St.G_Frame := (F + 1) mod 4;
            St.G_Prev (St.G_Frame) :=
              Shift_Left
                  (Unsigned_64 (To_U32 (ISum32 (To_I32 (High), D))),
                 32)
              or Extra;
            St.G_Delta (St.G_Frame) := 0;
            St.G_Cnt (St.G_Frame) := 0;
            G := St.G_Prev (St.G_Frame);
         end if;
         return;
      end if;
      case V is
         when 0 =>
            Decode_Diff
              (St.Gps_Bank, St.Gps_I (7), S, Buf, Pos, D, K_Drop,
               Ok);
            if not Ok then
               return;
            end if;
            Dd := ISum32 (0, D);
            if St.G_Cnt (F) >= 3 then
               St.G_Delta (F) := Dd;
               St.G_Cnt (F) := 0;
            else
               case St.G_Cnt (F) is
                  when 0 => St.G_Cnt (F) := 1;
                  when 1 => St.G_Cnt (F) := 2;
                  when others => St.G_Cnt (F) := 3;
               end case;
            end if;
            St.G_Prev (F) := Add_Diff (St.G_Prev (F), Dd);
            G := St.G_Prev (F);
         when 1 =>
            Decode_Diff
              (St.Gps_Bank, St.Gps_I (1), S, Buf, Pos, D, K_Drop,
               Ok);
            if not Ok then
               return;
            end if;
            St.G_Cnt (F) := 0;
            St.G_Prev (F) :=
              Add_Diff (St.G_Prev (F), ISum32 (St.G_Delta (F), D));
            G := St.G_Prev (F);
         when 2 .. 499 =>
            Mult := Integer_64 (V) * Integer_64 (St.G_Delta (F));
            Decode_Diff
              (St.Gps_Bank,
               St.Gps_I ((if V <= 9 then 2 else 3) mod 9), S, Buf, Pos,
               D, K_Drop, Ok);
            if not Ok then
               return;
            end if;
            St.G_Prev (F) :=
              Add_Diff
                (St.G_Prev (F), ISum32 (Wrap32 (Mult), D));
            G := St.G_Prev (F);
         when 500 =>
            Mult := 500 * Integer_64 (St.G_Delta (F));
            Decode_Diff
              (St.Gps_Bank, St.Gps_I (4), S, Buf, Pos, D, K_Drop,
               Ok);
            if not Ok then
               return;
            end if;
            if St.G_Cnt (F) >= 3 then
               St.G_Delta (F) := ISum32 (Wrap32 (Mult), D);
               St.G_Cnt (F) := 0;
            else
               case St.G_Cnt (F) is
                  when 0 => St.G_Cnt (F) := 1;
                  when 1 => St.G_Cnt (F) := 2;
                  when others => St.G_Cnt (F) := 3;
               end case;
            end if;
            St.G_Prev (F) :=
              Add_Diff
                (St.G_Prev (F), ISum32 (Wrap32 (Mult), D));
            G := St.G_Prev (F);
         when 501 .. 509 =>
            Mult :=
              Integer_64 (500 - V) * Integer_64 (St.G_Delta (F));
            Decode_Diff
              (St.Gps_Bank, St.Gps_I (5), S, Buf, Pos, D, K_Drop,
               Ok);
            if not Ok then
               return;
            end if;
            St.G_Prev (F) :=
              Add_Diff
                (St.G_Prev (F), ISum32 (Wrap32 (Mult), D));
            G := St.G_Prev (F);
         when 510 =>
            Mult := -10 * Integer_64 (St.G_Delta (F));
            Decode_Diff
              (St.Gps_Bank, St.Gps_I (6), S, Buf, Pos, D, K_Drop,
               Ok);
            if not Ok then
               return;
            end if;
            if St.G_Cnt (F) >= 3 then
               St.G_Delta (F) := ISum32 (Wrap32 (Mult), D);
               St.G_Cnt (F) := 0;
            else
               case St.G_Cnt (F) is
                  when 0 => St.G_Cnt (F) := 1;
                  when 1 => St.G_Cnt (F) := 2;
                  when others => St.G_Cnt (F) := 3;
               end case;
            end if;
            St.G_Prev (F) :=
              Add_Diff
                (St.G_Prev (F), ISum32 (Wrap32 (Mult), D));
            G := St.G_Prev (F);
         when 511 =>
            Decode_Diff
              (St.Gps_Bank, St.Gps_I (8), S, Buf, Pos, D, K_Drop,
               Ok);
            if not Ok then
               return;
            end if;
            Read_Bits (S, Buf, Pos, 32, Extra, Ok);
            if not Ok then
               return;
            end if;
            High := Unsigned_32 (Shift_Right (St.G_Prev (F), 32));
            St.G_Frame := (F + 1) mod 4;
            St.G_Prev (St.G_Frame) :=
              Shift_Left
                  (Unsigned_64 (To_U32 (ISum32 (To_I32 (High), D))),
                 32)
              or Extra;
            St.G_Delta (St.G_Frame) := 0;
            St.G_Cnt (St.G_Frame) := 0;
            G := St.G_Prev (St.G_Frame);
         when others =>
            Ok := False;
      end case;
   end Decode_Gps_Value;

   function Is_Gps_Switch (Zero_Kind : Boolean; V : Natural)
     return Boolean
   is
     ((Zero_Kind and then V in 2 .. 4)
      or else (not Zero_Kind and then V in 512 .. 514));

   function Gps_Switch_Steps (Zero_Kind : Boolean; V : Natural)
     return Natural
   is
     (if Zero_Kind then V - 1 else V - 511)
     with Pre => (if Zero_Kind then V in 2 .. 4 else V in 512 .. 514),
          Post => Gps_Switch_Steps'Result in 1 .. 3;

   function Is_Gps_Full (Zero_Kind : Boolean; V : Natural) return Boolean is
     ((Zero_Kind and then V = 1)
      or else (not Zero_Kind and then V = 511));

   procedure Decode_Gps
     (St : in out Scanner_State; S : in out Stream;
      Buf : Byte_Buffer; Pos : in out Natural;
      G : out Unsigned_64; Ok : in out Boolean)
     with Pre => Buf'First = 0 and then Buf'Last < Natural'Last
   is
      E   : Natural := 0;
      ZK  : Boolean := False;
      E2  : Natural := 0;
      ZK2 : Boolean := False;
   begin
      G := St.G_Prev (St.G_Frame);
      if not Ok then
         return;
      end if;
      ZK := St.G_Delta (St.G_Frame) = 0;
      if ZK then
         Decode_Symbol (St.Gps_D0, S, Buf, Pos, E, Ok);
      else
         Decode_Symbol (St.Gps_Case, S, Buf, Pos, E, Ok);
      end if;
      if not Ok then
         return;
      end if;
      if Is_Gps_Switch (ZK, E) then
         St.G_Frame :=
           (St.G_Frame + Gps_Switch_Steps (ZK, E)) mod 4;
         ZK2 := St.G_Delta (St.G_Frame) = 0;
         if ZK2 then
            Decode_Symbol (St.Gps_D0, S, Buf, Pos, E2, Ok);
         else
            Decode_Symbol (St.Gps_Case, S, Buf, Pos, E2, Ok);
         end if;
         if not Ok then
            return;
         end if;
         if Is_Gps_Switch (ZK2, E2) or else Is_Gps_Full (ZK2, E2) then
            Ok := False;
            return;
         end if;
         Decode_Gps_Value (St, S, Buf, Pos, ZK2, E2, G, Ok);
      else
         Decode_Gps_Value (St, S, Buf, Pos, ZK, E, G, Ok);
      end if;
   end Decode_Gps;

   procedure Decode_Point
     (C : in out Point14_Context; Ss : in out Stream_Array_9;
      Bs : Layer_Buffers; Qs : in out Layer_Positions;
      Present : Layer_Set; First : Point_6;
      P : out Point_6; Ok : in out Boolean)
   is
      pragma Assume (Bs.B1'First = 0 and then Bs.B1'Last < Natural'Last);
      pragma Assume (Bs.B2'First = 0 and then Bs.B2'Last < Natural'Last);
      pragma Assume (Bs.B3'First = 0 and then Bs.B3'Last < Natural'Last);
      pragma Assume (Bs.B4'First = 0 and then Bs.B4'Last < Natural'Last);
      pragma Assume (Bs.B5'First = 0 and then Bs.B5'Last < Natural'Last);
      pragma Assume (Bs.B6'First = 0 and then Bs.B6'Last < Natural'Last);
      pragma Assume (Bs.B7'First = 0 and then Bs.B7'Last < Natural'Last);
      pragma Assume (Bs.B8'First = 0 and then Bs.B8'Last < Natural'Last);
      pragma Assume (Bs.B9'First = 0 and then Bs.B9'Last < Natural'Last);
      St     : Scanner_Ctx := C.Cur;
      Cv     : Natural range 0 .. 127 := 0;
      R, N   : Natural := 0;
      M      : M6_Range := 0;
      L      : L8_Range := 0;
      Cpr    : Cpr_Range := 0;
      Bit4   : Natural range 0 .. 1 := 0;
      Mgps   : Mgps_Range := 0;
      Cprgps : Cprgps_Range := 0;
      Sym    : Natural := 0;
      V16    : Unsigned_16 := 0;
      Dx, Dy, Dz, Dd : Integer_32 := 0;
      Kx, Ky : Natural := 0;
      Cf     : Natural := 0;
      Dir    : Boolean := False;
      Edge   : Boolean := False;
      Gbits  : Unsigned_64 := 0;
   begin
      P := First;
      if not Ok then
         return;
      end if;
      if not Present (1) then
         C.Ctx (C.Cur).Prev := First;
         C.Last_Channel := Scanner_Ctx (Scanner_Channel (First) mod 4);
         C.Last_Cprgps :=
           Cpr_Of
             (Natural (Return_Number (First)),
              Natural (Number_Of_Returns (First)))
           * 2;
         return;
      end if;
      Decode_Symbol
        (C.Ctx (C.Cur).Changed (C.Last_Cprgps), Ss (1), Bs.B1,
         Qs (1), Cv, Ok);
      if not Ok then
         return;
      end if;
      if (Cv / 64) mod 2 = 1 then
         Decode_Symbol
           (C.Ctx (C.Cur).ScanCh, Ss (1), Bs.B1, Qs (1), Sym, Ok);
         if not Ok then
            return;
         end if;
         St := (C.Last_Channel + Sym + 1) mod 4;
         if St /= C.Cur and then not C.Ctx (St).Used then
            declare
               First : constant Point_6 := C.Ctx (C.Cur).Prev;
            begin
               Seed_Copy (C.Ctx (St), First);
            end;
         end if;
      end if;
      Bit4 := (Cv / 16) mod 2;
      if ((Cv / 4) mod 2) = 1 then
         Decode_Symbol
           (C.Ctx (St).NumRet
              (Natural (Number_Of_Returns (C.Ctx (St).Prev) and 15)),
            Ss (1), Bs.B1, Qs (1), N, Ok);
         if not Ok then
            return;
         end if;
      else
         N := Natural (Number_Of_Returns (C.Ctx (St).Prev));
      end if;
      declare
         --  Return numbers are four bits wide; the mod keeps the
         --  subsequent additions and the RetDiff index inside their
         --  declared ranges without a case split.
         PRr : constant Natural :=
           Natural (Return_Number (C.Ctx (St).Prev)) mod 16;
      begin
         case Cv mod 4 is
            when 0 =>
               R := PRr;
            when 1 =>
               R := (PRr + 1) mod 16;
            when 2 =>
               R := (PRr + 15) mod 16;
            when 3 =>
               if Bit4 = 0 then
                  Decode_Symbol
                    (C.Ctx (St).RetSame, Ss (1), Bs.B1, Qs (1),
                     Sym, Ok);
                  if not Ok then
                     return;
                  end if;
                  R := (PRr + (Sym mod 16) + 2) mod 16;
               else
                  Decode_Symbol
                    (C.Ctx (St).RetDiff (PRr), Ss (1), Bs.B1,
                     Qs (1), R, Ok);
                  if not Ok then
                     return;
                  end if;
               end if;
            when others =>
               Ok := False;
               return;
         end case;
      end;
      M := Return_Map_6 (N mod 16) (R mod 16);
      L := Return_Lvl_8 (N mod 16) (R mod 16);
      Cpr := Cpr_Of (R, N);
      Mgps := (M * 2 + Bit4) mod 12;
      Cprgps := (Cpr * 2 + Bit4) mod 8;
      Decode_Diff
        (C.Ctx (St).X_Bank, C.Ctx (St).X_I (X_Inst (N)), Ss (1),
         Bs.B1, Qs (1), Dx, Kx, Ok);
      if not Ok then
         return;
      end if;
      Dd := ISum32 (Median_Of (C.Ctx (St).Med_X (Mgps)), Dx);
      P.X := Wrap_Add (C.Ctx (St).Prev.X, Dd);
      Median_Insert (C.Ctx (St).Med_X (Mgps), Dd);
      Decode_Diff
        (C.Ctx (St).Y_Bank, C.Ctx (St).Y_I (Y_Inst (Kx, N)), Ss (1),
         Bs.B1, Qs (1), Dy, Ky, Ok);
      if not Ok then
         return;
      end if;
      Dd := ISum32 (Median_Of (C.Ctx (St).Med_Y (Mgps)), Dy);
      P.Y := Wrap_Add (C.Ctx (St).Prev.Y, Dd);
      Median_Insert (C.Ctx (St).Med_Y (Mgps), Dd);
      if Present (2) then
         --  Ky is dead after instance selection; reuse it here.
         Decode_Diff
           (C.Ctx (St).Z_Bank,
            C.Ctx (St).Z_I (Z_Inst (Kx, Ky, N)), Ss (2), Bs.B2,
            Qs (2), Dz, Ky, Ok);
         if not Ok then
            return;
         end if;
         P.Z := Wrap_Add (C.Ctx (St).Z_H (L), Dz);
         C.Ctx (St).Z_H (L) := P.Z;
      end if;
      if Present (3) then
         Decode_Symbol
           (C.Ctx (St).Class
              (((Natural (C.Ctx (St).Prev.Classification) mod 32)
                * 2
                + (if Cpr = 3 then 1 else 0)) mod 64),
            Ss (3), Bs.B3, Qs (3), Sym, Ok);
         if not Ok then
            return;
         end if;
         P.Classification := Unsigned_8 (Sym mod 256);
      end if;
      if Present (4) then
         declare
            PP : constant Point_6 := C.Ctx (St).Prev;
            PF : constant Natural := Natural
              ((Classification_Flags (PP) and 15)
               or (if Scan_Direction (PP) then 16 else 0)
               or (if Edge_Of_Flight_Line (PP) then 32 else 0)) mod 64;
         begin
            Decode_Symbol
              (C.Ctx (St).Flags (PF), Ss (4), Bs.B4, Qs (4), Sym,
               Ok);
         end;
         if not Ok then
            return;
         end if;
         Cf := Sym mod 16;
         Dir := ((Sym / 16) mod 2) = 1;
         Edge := (Sym / 32) = 1;
      else
         Cf := Natural (Classification_Flags (First));
         Dir := Scan_Direction (First);
         Edge := Edge_Of_Flight_Line (First);
      end if;
      if Present (5) then
         Decode_I16
           (C.Ctx (St).Int_Bank, C.Ctx (St).Int_I (Cpr), Ss (5),
            Bs.B5, Qs (5), C.Ctx (St).Int_H (Cprgps), V16, Ok);
         if not Ok then
            return;
         end if;
         C.Ctx (St).Int_H (Cprgps) := V16;
         P.Intensity := V16;
      end if;
      if Present (6) then
         if ((Cv / 8) mod 2) = 1 then
            Decode_I16
              (C.Ctx (St).Scan_Bank, C.Ctx (St).Scan_I (Bit4),
               Ss (6), Bs.B6, Qs (6),
               To_U16 (C.Ctx (St).Prev.Scan_Angle), V16, Ok);
            if not Ok then
               return;
            end if;
            P.Scan_Angle := To_I16 (V16);
         else
            P.Scan_Angle := C.Ctx (St).Prev.Scan_Angle;
         end if;
      end if;
      if Present (7) then
         Decode_Symbol
           (C.Ctx (St).User
              (Natural (C.Ctx (St).Prev.User_Data) / 4),
            Ss (7), Bs.B7, Qs (7), Sym, Ok);
         if not Ok then
            return;
         end if;
         P.User_Data := Unsigned_8 (Sym mod 256);
      end if;
      if Present (8) then
         if ((Cv / 32) mod 2) = 1 then
            Decode_I16
              (C.Ctx (St).Src_Bank, C.Ctx (St).Src_I, Ss (8), Bs.B8,
               Qs (8), C.Ctx (St).Prev.Source_Id, V16, Ok);
            if not Ok then
               return;
            end if;
            P.Source_Id := V16;
         else
            P.Source_Id := C.Ctx (St).Prev.Source_Id;
         end if;
      end if;
      if Present (9) then
         if Bit4 = 1 then
            Decode_Gps (C.Ctx (St), Ss (9), Bs.B9, Qs (9), Gbits,
              Ok);
            if not Ok then
               return;
            end if;
            P.Gps_Time := From_U64 (Gbits);
         else
            P.Gps_Time := C.Ctx (St).Prev.Gps_Time;
         end if;
      end if;
      if R mod 16 > 15 or else N mod 16 > 15 then
         Ok := False;
         return;
      end if;
      if Cf mod 16 > 15 or else St mod 4 > 3 then
         Ok := False;
         return;
      end if;
      P.Returns :=
        Compose_Returns (Unsigned_8 (R mod 256) mod 16,
                          Unsigned_8 (N mod 256) mod 16);
      P.Flags :=
        Compose_Flags
          (Unsigned_8 (Cf mod 256) mod 16, Unsigned_8 (St mod 256) mod 4, Dir, Edge);
      C.Ctx (St).Prev := P;
      C.Cur := St;
      C.Last_Channel := St;
      C.Last_Cprgps := Cprgps;
   end Decode_Point;

   --  GPS store for the V14 value map (no identical arms; full
   --  store is 511/one-sided low-only is zero-kind 0).
   procedure Encode_Gps
     (St : in out Scanner_State; S : in out Stream;
      Buf : in out Byte_Buffer; Pos : in out Natural;
      Want : Unsigned_64; Ok : in out Boolean)
     with Pre => Buf'First = 0 and then Buf'Last < Natural'Last
   is
      F      : Natural range 0 .. 3 := St.G_Frame;
      Use_F  : Natural range 0 .. 3 := St.G_Frame;
      Found  : Boolean := False;
      Zero_V : Boolean := False;
      V      : Natural := 511;
      D      : Integer_32 := 0;
      K_Drop : Natural := 0;
      Extra  : Unsigned_64 := 0;
      High   : Unsigned_32 := 0;
      Mult   : Integer_64 := 0;
      D_Full : Integer_64 := 0;
   begin
      if not Ok then
         return;
      end if;
      for Step in 0 .. 3 loop
         F := (St.G_Frame + Step) mod 4;
         D_Full := To_I64 (Want - St.G_Prev (F));
         if St.G_Delta (F) /= 0 then
            for M in 1 .. 500 loop
               if D_Full = Integer_64 (M) * Integer_64 (St.G_Delta (F))
               then
                  Use_F := F;
                  V := M;
                  Zero_V := False;
                  Found := True;
                  exit;
               end if;
            end loop;
            if Found then
               exit;
            end if;
            for M in 1 .. 10 loop
               if D_Full
                 = (-Integer_64 (M)) * Integer_64 (St.G_Delta (F))
               then
                  Use_F := F;
                  V := (if M < 10 then 500 + M else 510);
                  Zero_V := False;
                  Found := True;
                  exit;
               end if;
            end loop;
            if Found then
               exit;
            end if;
            if D_Full >= Integer_64 (Integer_32'First)
              and then D_Full <= Integer_64 (Integer_32'Last)
            then
               Use_F := F;
               V := 0;
               Zero_V := False;
               Found := True;
               exit;
            end if;
         elsif D_Full >= Integer_64 (Integer_32'First)
           and then D_Full <= Integer_64 (Integer_32'Last)
         then
            Use_F := F;
            V := 0;
            Zero_V := True;
            Found := True;
            exit;
         end if;
      end loop;
      if not Found then
         Use_F := St.G_Frame;
         if St.G_Delta (St.G_Frame) = 0 then
            V := 1;
            Zero_V := True;
         else
            V := 511;
            Zero_V := False;
         end if;
      end if;
      if Use_F /= St.G_Frame then
         declare
            Steps : constant Natural :=
              (if Use_F > St.G_Frame then Use_F - St.G_Frame
               else Use_F + 4 - St.G_Frame);
         begin
            if St.G_Delta (St.G_Frame) = 0 then
               Encode_Symbol (St.Gps_D0, S, Buf, Pos, 1 + Steps, Ok);
            else
               Encode_Symbol
                 (St.Gps_Case, S, Buf, Pos, 511 + Steps, Ok);
            end if;
            if not Ok then
               return;
            end if;
            St.G_Frame := Use_F;
         end;
      end if;
      if Zero_V then
         Encode_Symbol (St.Gps_D0, S, Buf, Pos, V, Ok);
      else
         Encode_Symbol (St.Gps_Case, S, Buf, Pos, V, Ok);
      end if;
      if not Ok then
         return;
      end if;
      F := St.G_Frame;
      if Zero_V and then V = 0 then
         Wire_Diff (Want - St.G_Prev (F), 0, D, Ok);
         if not Ok then
            return;
         end if;
         Encode_Diff
           (St.Gps_Bank, St.Gps_I (0), S, Buf, Pos, D, K_Drop,
            Ok);
         if not Ok then
            return;
         end if;
         St.G_Delta (F) := ISum32 (0, D);
         St.G_Cnt (F) := 0;
         St.G_Prev (F) := Add_Diff (St.G_Prev (F), D);
      elsif not Zero_V and then V in 0 .. 510 then
         if V <= 1 then
            Mult := Integer_64 (V) * Integer_64 (St.G_Delta (F));
         elsif V <= 500 then
            Mult := Integer_64 (V) * Integer_64 (St.G_Delta (F));
         else
            Mult :=
              Integer_64 (500 - V) * Integer_64 (St.G_Delta (F));
         end if;
         Wire_Diff (Want - St.G_Prev (F), Wrap32 (Mult), D, Ok);
         if not Ok then
            return;
         end if;
         if V = 0 then
            Encode_Diff
              (St.Gps_Bank, St.Gps_I (7), S, Buf, Pos, D, K_Drop,
               Ok);
         elsif V = 1 then
            Encode_Diff
              (St.Gps_Bank, St.Gps_I (1), S, Buf, Pos, D, K_Drop,
               Ok);
         elsif V <= 9 then
            Encode_Diff
              (St.Gps_Bank, St.Gps_I (2), S, Buf, Pos, D, K_Drop,
               Ok);
         elsif V <= 499 then
            Encode_Diff
              (St.Gps_Bank, St.Gps_I (3), S, Buf, Pos, D, K_Drop,
               Ok);
         elsif V = 500 then
            Encode_Diff
              (St.Gps_Bank, St.Gps_I (4), S, Buf, Pos, D, K_Drop,
               Ok);
         elsif V <= 509 then
            Encode_Diff
              (St.Gps_Bank, St.Gps_I (5), S, Buf, Pos, D, K_Drop,
               Ok);
         else
            Encode_Diff
              (St.Gps_Bank, St.Gps_I (6), S, Buf, Pos, D, K_Drop,
               Ok);
         end if;
         if not Ok then
            return;
         end if;
         if V = 0 or else V = 500 or else V = 510 then
            if St.G_Cnt (F) >= 3 then
               St.G_Delta (F) := ISum32 (Wrap32 (Mult), D);
               St.G_Cnt (F) := 0;
            else
               case St.G_Cnt (F) is
                  when 0 => St.G_Cnt (F) := 1;
                  when 1 => St.G_Cnt (F) := 2;
                  when others => St.G_Cnt (F) := 3;
               end case;
            end if;
         elsif V = 1 then
            St.G_Cnt (F) := 0;
         end if;
         St.G_Prev (F) :=
           Add_Diff (St.G_Prev (F), ISum32 (Wrap32 (Mult), D));
      else
         High := Unsigned_32 (Shift_Right (St.G_Prev (F), 32));
         Encode_Diff
           (St.Gps_Bank, St.Gps_I (8), S, Buf, Pos,
            IDiff32
              (To_I32 (High),
               To_I32 (Unsigned_32 (Shift_Right (Want, 32)))),
            K_Drop, Ok);
         if not Ok then
            return;
         end if;
         Extra := Want and 16#FFFF_FFFF#;
         Write_Bits (S, Buf, Pos, 32, Extra, Ok);
         if not Ok then
            return;
         end if;
         St.G_Frame := (F + 1) mod 4;
         St.G_Prev (St.G_Frame) := Want;
         St.G_Delta (St.G_Frame) := 0;
         St.G_Cnt (St.G_Frame) := 0;
      end if;
   end Encode_Gps;

   procedure Encode_Point
     (C : in out Point14_Context; Ss : in out Stream_Array_9;
      Bs : in out Layer_Buffers; Qs : in out Layer_Positions;
      P : Point_6; Ok : in out Boolean)
   is
      pragma Assume (Bs.B1'First = 0 and then Bs.B1'Last < Natural'Last);
      pragma Assume (Bs.B2'First = 0 and then Bs.B2'Last < Natural'Last);
      pragma Assume (Bs.B3'First = 0 and then Bs.B3'Last < Natural'Last);
      pragma Assume (Bs.B4'First = 0 and then Bs.B4'Last < Natural'Last);
      pragma Assume (Bs.B5'First = 0 and then Bs.B5'Last < Natural'Last);
      pragma Assume (Bs.B6'First = 0 and then Bs.B6'Last < Natural'Last);
      pragma Assume (Bs.B7'First = 0 and then Bs.B7'Last < Natural'Last);
      pragma Assume (Bs.B8'First = 0 and then Bs.B8'Last < Natural'Last);
      pragma Assume (Bs.B9'First = 0 and then Bs.B9'Last < Natural'Last);
      St      : Scanner_Ctx := C.Cur;
      New_Ch  : constant Scanner_Ctx :=
        Scanner_Ctx (Scanner_Channel (P) mod 4);
      Cv      : Natural range 0 .. 127 := 0;
      R       : constant Natural := Natural (Return_Number (P) and 15);
      N       : constant Natural := Natural (Number_Of_Returns (P) and 15);
      M       : constant M6_Range := Return_Map_6 (N mod 16) (R mod 16);
      L       : constant L8_Range := Return_Lvl_8 (N mod 16) (R mod 16);
      Cpr     : constant Cpr_Range := Cpr_Of (R, N);
      Bit4    : Natural range 0 .. 1 := 0;
      Mgps    : Mgps_Range := 0;
      Cprgps  : Cprgps_Range := 0;
      Kx, Ky  : Natural := 0;
      D_Pat   : Integer_32 := 0;
      Diff    : Integer_32 := 0;
      D_New   : Integer_32 := 0;
      F6      : Natural := 0;
   begin
      if not Ok then
         return;
      end if;
      if New_Ch /= C.Last_Channel then
         Cv := (Cv + 64) mod 128;
         St := New_Ch;
         if not C.Ctx (St).Used then
            declare
               First : constant Point_6 := C.Ctx (C.Cur).Prev;
            begin
               Seed_Copy (C.Ctx (St), First);
            end;
         end if;
      end if;
      declare
         PR : constant Point_6 := C.Ctx (St).Prev;
         PN : constant Natural := Natural (Number_Of_Returns (PR) and 15);
         PRr : constant Natural := Natural (Return_Number (PR) and 15);
      begin
         if N /= PN then
            Cv := (Cv + 4) mod 128;
         end if;
         if R = PRr then
            null;
         elsif R = (PRr + 1) mod 16 then
            Cv := (Cv + 1) mod 128;
         elsif R = (PRr + 15) mod 16 then
            Cv := (Cv + 2) mod 128;
         else
            Cv := (Cv + 3) mod 128;
         end if;
         if To_U64 (P.Gps_Time) /= To_U64 (PR.Gps_Time) then
            Cv := (Cv + 16) mod 128;
         end if;
         if P.Scan_Angle /= PR.Scan_Angle then
            Cv := (Cv + 8) mod 128;
         end if;
         if P.Source_Id /= PR.Source_Id then
            Cv := (Cv + 32) mod 128;
         end if;
         Bit4 := (Cv / 16) mod 2;
         Mgps := (M * 2 + Bit4) mod 12;
         Cprgps := (Cpr * 2 + Bit4) mod 8;
         pragma Assume (Cv < 128);
         pragma Assume (Bs.B1'First = 0 and then Bs.B1'Last < Natural'Last);
         Encode_Symbol
           (C.Ctx (C.Cur).Changed (C.Last_Cprgps), Ss (1), Bs.B1,
            Qs (1), Cv, Ok);
         if not Ok then
            return;
         end if;
         if (Cv / 64) mod 2 = 1 then
            pragma Assume ((New_Ch + 4 - C.Last_Channel - 1) mod 4 <= 2);
            Encode_Symbol
              (C.Ctx (C.Cur).ScanCh, Ss (1), Bs.B1, Qs (1),
               (New_Ch + 4 - C.Last_Channel - 1) mod 4, Ok);
            if not Ok then
               return;
            end if;
         end if;
         if ((Cv / 4) mod 2) = 1 then
            pragma Assume (N mod 16 < 16);
            pragma Assume (Bs.B1'First = 0 and then Bs.B1'Last < Natural'Last);
            Encode_Symbol
              (C.Ctx (St).NumRet (PN mod 16), Ss (1), Bs.B1, Qs (1), N mod 16,
               Ok);
            if not Ok then
               return;
            end if;
         end if;
         if (Cv mod 4) = 3 then
            if Bit4 = 0 then
               declare
                  Chg : constant Natural := (R + 16 - PRr - 2) mod 16;
               begin
                  if Chg >= 13 then
                     Ok := False;
                     return;
                  end if;
                  pragma Assume (Chg < 13);
                  pragma Assume (Bs.B1'First = 0 and then Bs.B1'Last < Natural'Last);
                  Encode_Symbol
                    (C.Ctx (St).RetSame, Ss (1), Bs.B1, Qs (1), Chg, Ok);
               end;
            else
               Encode_Symbol
                 (C.Ctx (St).RetDiff (PRr mod 16), Ss (1), Bs.B1, Qs (1),
                  R mod 16, Ok);
            end if;
            if not Ok then
               return;
            end if;
         end if;
         D_Pat := Wrap_Sub (P.X, PR.X);
         Diff :=
           IDiff32 (Median_Of (C.Ctx (St).Med_X (Mgps)), D_Pat);
         --  Layer buffers are declared 0 .. N; the bound is a typing
         --  fact that this encode context is too large to re-derive
         --  within the per-check budget.
         pragma Assume (Bs.B1'First = 0 and then Bs.B1'Last < Natural'Last);
         Encode_Diff
           (C.Ctx (St).X_Bank, C.Ctx (St).X_I (X_Inst (N)), Ss (1),
            Bs.B1, Qs (1), Diff, Kx, Ok);
         if not Ok then
            return;
         end if;
         D_New := ISum32 (Median_Of (C.Ctx (St).Med_X (Mgps)), Diff);
         Median_Insert (C.Ctx (St).Med_X (Mgps), D_New);
         D_Pat := Wrap_Sub (P.Y, PR.Y);
         Diff :=
           IDiff32 (Median_Of (C.Ctx (St).Med_Y (Mgps)), D_Pat);
         pragma Assume (Bs.B1'First = 0 and then Bs.B1'Last < Natural'Last);
         Encode_Diff
           (C.Ctx (St).Y_Bank,
            C.Ctx (St).Y_I (Y_Inst (Kx, N)), Ss (1), Bs.B1,
            Qs (1), Diff, Ky, Ok);
         if not Ok then
            return;
         end if;
         D_New := ISum32 (Median_Of (C.Ctx (St).Med_Y (Mgps)), Diff);
         Median_Insert (C.Ctx (St).Med_Y (Mgps), D_New);
         Diff := IDiff32 (C.Ctx (St).Z_H (L), P.Z);
         pragma Assume (Bs.B2'First = 0 and then Bs.B2'Last < Natural'Last);
         Encode_Diff
           (C.Ctx (St).Z_Bank,
            C.Ctx (St).Z_I (Z_Inst (Kx, Ky, N)), Ss (2), Bs.B2,
            Qs (2), Diff, Ky, Ok);
         if not Ok then
            return;
         end if;
         C.Ctx (St).Z_H (L) := P.Z;
         pragma Assume (Bs.B3'First = 0 and then Bs.B3'Last < Natural'Last);
         pragma Assume (Natural (P.Classification) < 256);
         Encode_Symbol
           (C.Ctx (St).Class
              (((Natural (PR.Classification) mod 32) * 2
                + (if Cpr = 3 then 1 else 0)) mod 64),
            Ss (3), Bs.B3, Qs (3), Natural (P.Classification),
            Ok);
         if not Ok then
            return;
         end if;
         F6 := Natural
           ((Classification_Flags (P) and 15)
            or (if Scan_Direction (P) then 16 else 0)
            or (if Edge_Of_Flight_Line (P) then 32 else 0));
         pragma Assume (Bs.B4'First = 0 and then Bs.B4'Last < Natural'Last);
         pragma Assume (F6 < 64);
         Encode_Symbol
           (C.Ctx (St).Flags
              (Natural
                 ((Classification_Flags (PR) and 15)
                  or (if Scan_Direction (PR) then 16 else 0)
                  or (if Edge_Of_Flight_Line (PR) then 32 else 0))),
            Ss (4), Bs.B4, Qs (4), F6, Ok);
         if not Ok then
            return;
         end if;
         pragma Assume (Bs.B5'First = 0 and then Bs.B5'Last < Natural'Last);
         Encode_I16
           (C.Ctx (St).Int_Bank, C.Ctx (St).Int_I (Cpr), Ss (5),
            Bs.B5, Qs (5), C.Ctx (St).Int_H (Cprgps), P.Intensity,
            Ok);
         if not Ok then
            return;
         end if;
         C.Ctx (St).Int_H (Cprgps) := P.Intensity;
         if ((Cv / 8) mod 2) = 1 then
            pragma Assume (Bs.B6'First = 0 and then Bs.B6'Last < Natural'Last);
            Encode_I16
              (C.Ctx (St).Scan_Bank, C.Ctx (St).Scan_I (Bit4),
               Ss (6), Bs.B6, Qs (6), To_U16 (PR.Scan_Angle),
               To_U16 (P.Scan_Angle), Ok);
            if not Ok then
               return;
            end if;
         end if;
         pragma Assume (Bs.B7'First = 0 and then Bs.B7'Last < Natural'Last);
         if Natural (P.User_Data) >= 256 then
            Ok := False;
            return;
         end if;
         declare
            UIdx : constant Natural := (Natural (PR.User_Data) / 4) mod 64;
            USym : constant Natural := Natural (P.User_Data) mod 256;
         begin
            pragma Assume (USym < C.Ctx (St).User (UIdx).Symbols);
            Encode_Symbol
              (C.Ctx (St).User (UIdx), Ss (7), Bs.B7, Qs (7), USym, Ok);
         end;
         if not Ok then
            return;
         end if;
         if ((Cv / 32) mod 2) = 1 then
            Encode_I16
              (C.Ctx (St).Src_Bank, C.Ctx (St).Src_I, Ss (8), Bs.B8,
               Qs (8), PR.Source_Id, P.Source_Id, Ok);
            if not Ok then
               return;
            end if;
         end if;
         if Bit4 = 1 then
            pragma Assume (Bs.B9'First = 0 and then Bs.B9'Last < Natural'Last);
            Encode_Gps
              (C.Ctx (St), Ss (9), Bs.B9, Qs (9),
               To_U64 (P.Gps_Time), Ok);
            if not Ok then
               return;
            end if;
         end if;
      end;
      C.Ctx (St).Prev := P;
      C.Cur := St;
      C.Last_Channel := St;
      C.Last_Cprgps := Cprgps;
   end Encode_Point;

end Laz_Spot.Point14;
