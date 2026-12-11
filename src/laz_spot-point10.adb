with Ada.Unchecked_Conversion;

package body Laz_Spot.Point10
  with SPARK_Mode => On
is

   function To_I8 is new Ada.Unchecked_Conversion (Unsigned_8, Integer_8);
   function To_U8 is new Ada.Unchecked_Conversion (Integer_8, Unsigned_8);
   function To_I32 is new Ada.Unchecked_Conversion
     (Unsigned_32, Integer_32);
   function To_U32 is new Ada.Unchecked_Conversion
     (Integer_32, Unsigned_32);

   function Wrap_Add (A, B : Integer_32) return Integer_32 is
     (To_I32 (To_U32 (A) + To_U32 (B)));

   function Wrap_Sub (A, B : Integer_32) return Integer_32 is
     (To_I32 (To_U32 (A) - To_U32 (B)));

   function Int_Inst (M : Natural) return Natural is
     (if M <= 2 then M else 3)
     with Post => Int_Inst'Result in Intensity_Instances'Range;

   function X_Inst (N : Natural) return Natural is
     --  R1 names the two instances only as "n = 1" vs "n /= 1";
     --  single-return pulses use 1, matching the dY/dZ +1 rule.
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

   procedure Median_Insert (M : in out Streaming_Median; V : Integer_32) is
      Med  : constant Integer_32 := M.Vals (2);
      Drop : Boolean := M.Drop_High;
      Tmp  : Sorted_Five;
      T    : Integer_32;
      J    : Natural;
   begin
      if V < Med then
         Drop := True;
      elsif V > Med then
         Drop := False;
      else
         Drop := not M.Drop_High;
      end if;
      if M.Drop_High then
         Tmp :=
           [M.Vals (0), M.Vals (1), M.Vals (2), M.Vals (3), V];
      else
         Tmp :=
           [M.Vals (1), M.Vals (2), M.Vals (3), M.Vals (4), V];
      end if;
      for I in 1 .. 4 loop
         J := I;
         while J > 0 and then Tmp (J) < Tmp (J - 1) loop
            pragma Loop_Invariant (J <= 4);
            T := Tmp (J);
            Tmp (J) := Tmp (J - 1);
            Tmp (J - 1) := T;
            J := J - 1;
         end loop;
      end loop;
      M.Vals := Tmp;
      M.Drop_High := Drop;
   end Median_Insert;

   procedure Init_Context (C : out Point10_Context; First : Point_0) is
   begin
      C.Bit_Byte := [others => <>];
      C.Class := [others => <>];
      C.Scan := [others => <>];
      C.User_Data := [others => <>];
      Init_Symbols (C.Changed, 64);
      for I in BB_Range loop
         Init_Symbols (C.Bit_Byte (I), 256);
         Init_Symbols (C.Class (I), 256);
         Init_Symbols (C.User_Data (I), 256);
      end loop;
      for I in Scan_Codecs'Range loop
         Init_Symbols (C.Scan (I), 256);
      end loop;
      Init_Bank (C.Int_Bank);
      for I in Intensity_Instances'Range loop
         Init_Instance (C.Int_I (I), 16);
      end loop;
      Init_Bank (C.Src_Bank);
      Init_Instance (C.Src_I, 16);
      pragma Assert (C.Src_I.Bits = 16);
      Init_Bank (C.X_Bank);
      for I in X_Instances'Range loop
         Init_Instance (C.X_I (I), 32);
      end loop;
      Init_Bank (C.Y_Bank);
      for I in Y_Instances'Range loop
         Init_Instance (C.Y_I (I), 32);
      end loop;
      Init_Bank (C.Z_Bank);
      for I in Z_Instances'Range loop
         Init_Instance (C.Z_I (I), 32);
      end loop;
      C.Int_H := [others => 0];
      C.Z_H := [others => 0];
      for I in M_Range loop
         C.Med_X (I) := (Vals => [others => 0], Drop_High => True);
         C.Med_Y (I) := (Vals => [others => 0], Drop_High => True);
      end loop;
      C.Prev := First;
   end Init_Context;

   procedure Decode_Next
     (C : in out Point10_Context; S : in out Stream;
      Buf : Byte_Buffer; Pos : in out Natural;
      P : out Point_0; Ok : in out Boolean)
   is
      Cv    : Natural := 0;
      BB    : Unsigned_8 := 0;
      R, N  : Natural := 0;
      M, L  : Natural := 0;
      Sym   : Natural := 0;
      V16   : Unsigned_16 := 0;
      Xd, Yd, Zd, D : Integer_32 := 0;
      K_X, K_Y : Natural := 0;
   begin
      P := C.Prev;
      if not Ok then
         return;
      end if;
      Decode_Symbol (C.Changed, S, Buf, Pos, Cv, Ok);
      if not Ok then
         return;
      end if;
      if (Cv / 32) mod 2 = 1 then
         Decode_Symbol
           (C.Bit_Byte (Natural (C.Prev.Flags)), S, Buf, Pos, Sym,
            Ok);
         if not Ok then
            return;
         end if;
         BB := Unsigned_8 (Sym);
      else
         BB := C.Prev.Flags;
      end if;
      P.Flags := BB;
      R := Natural (BB and 7);
      N := Natural (Shift_Right (BB, 3) and 7);
      M := Return_Map (N) (R);
      L := Return_Level (N) (R);
      if (Cv / 16) mod 2 = 1 then
         Decode_I16
           (C.Int_Bank, C.Int_I (Int_Inst (M)), S, Buf, Pos,
            C.Int_H (M), V16, Ok);
         if not Ok then
            return;
         end if;
         C.Int_H (M) := V16;
         P.Intensity := V16;
      else
         P.Intensity := C.Int_H (M);
      end if;
      if (Cv / 8) mod 2 = 1 then
         Decode_Symbol
           (C.Class (Natural (C.Prev.Classification)), S, Buf, Pos,
            Sym, Ok);
         if not Ok then
            return;
         end if;
         P.Classification := Unsigned_8 (Sym);
      end if;
      if (Cv / 4) mod 2 = 1 then
         Decode_Symbol
           (C.Scan (Natural (Shift_Right (BB, 6) and 1)), S, Buf,
            Pos, Sym, Ok);
         if not Ok then
            return;
         end if;
         P.Scan_Angle :=
           To_I8 (To_U8 (C.Prev.Scan_Angle) + Unsigned_8 (Sym));
      end if;
      if (Cv / 2) mod 2 = 1 then
         Decode_Symbol
           (C.User_Data (Natural (C.Prev.User_Data)), S, Buf, Pos,
            Sym, Ok);
         if not Ok then
            return;
         end if;
         P.User_Data := Unsigned_8 (Sym);
      end if;
      if Cv mod 2 = 1 then
         Decode_I16
           (C.Src_Bank, C.Src_I, S, Buf, Pos, C.Prev.Source_Id,
            V16, Ok);
         if not Ok then
            return;
         end if;
         P.Source_Id := V16;
      end if;
      Decode_Diff
        (C.X_Bank, C.X_I (X_Inst (N)), S, Buf, Pos, Xd, K_X, Ok);
      if not Ok then
         return;
      end if;
      D := ISum32 (Median_Of (C.Med_X (M)), Xd);
      P.X := Wrap_Add (C.Prev.X, D);
      Median_Insert (C.Med_X (M), D);
      Decode_Diff
        (C.Y_Bank, C.Y_I (Y_Inst (K_X, N)), S, Buf, Pos, Yd, K_Y,
         Ok);
      if not Ok then
         return;
      end if;
      D := ISum32 (Median_Of (C.Med_Y (M)), Yd);
      P.Y := Wrap_Add (C.Prev.Y, D);
      Median_Insert (C.Med_Y (M), D);
      --  K_Y is dead after instance selection; reuse it for dZ.
      Decode_Diff
        (C.Z_Bank, C.Z_I (Z_Inst (K_X, K_Y, N)), S, Buf, Pos, Zd,
         K_Y, Ok);
      if not Ok then
         return;
      end if;
      P.Z := ISum32 (C.Z_H (L), Zd);
      C.Z_H (L) := P.Z;
      C.Prev := P;
   end Decode_Next;

   procedure Encode_Next
     (C : in out Point10_Context; S : in out Stream;
      Buf : in out Byte_Buffer; Pos : in out Natural;
      P : Point_0; Ok : in out Boolean)
   is
      Cv       : Natural := 0;
      R, N     : Natural := 0;
      M        : Natural := 0;
      L        : Natural := 0;
      D_Pat    : Integer_32 := 0;
      Diff     : Integer_32 := 0;
      D_New    : Integer_32 := 0;
      K_X, K_Y : Natural := 0;
   begin
      if not Ok then
         return;
      end if;
      R := Natural (P.Flags and 7);
      N := Natural (Shift_Right (P.Flags, 3) and 7);
      M := Return_Map (N) (R);
      L := Return_Level (N) (R);
      if P.Flags /= C.Prev.Flags then
         Cv := Cv + 32;
      end if;
      if P.Intensity /= C.Int_H (M) then
         Cv := Cv + 16;
      end if;
      if P.Classification /= C.Prev.Classification then
         Cv := Cv + 8;
      end if;
      if P.Scan_Angle /= C.Prev.Scan_Angle then
         Cv := Cv + 4;
      end if;
      if P.User_Data /= C.Prev.User_Data then
         Cv := Cv + 2;
      end if;
      if P.Source_Id /= C.Prev.Source_Id then
         Cv := Cv + 1;
      end if;
      Encode_Symbol (C.Changed, S, Buf, Pos, Cv, Ok);
      if not Ok then
         return;
      end if;
      if (Cv / 32) mod 2 = 1 then
         Encode_Symbol
           (C.Bit_Byte (Natural (C.Prev.Flags)), S, Buf, Pos,
            Natural (P.Flags), Ok);
         if not Ok then
            return;
         end if;
      end if;
      if (Cv / 16) mod 2 = 1 then
         Encode_I16
           (C.Int_Bank, C.Int_I (Int_Inst (M)), S, Buf, Pos,
            C.Int_H (M), P.Intensity, Ok);
         if not Ok then
            return;
         end if;
         C.Int_H (M) := P.Intensity;
      end if;
      if (Cv / 8) mod 2 = 1 then
         Encode_Symbol
           (C.Class (Natural (C.Prev.Classification)), S, Buf, Pos,
            Natural (P.Classification), Ok);
         if not Ok then
            return;
         end if;
      end if;
      if (Cv / 4) mod 2 = 1 then
         Encode_Symbol
           (C.Scan (Natural (Shift_Right (P.Flags, 6) and 1)), S,
            Buf, Pos,
            Natural (To_U8 (P.Scan_Angle) - To_U8 (C.Prev.Scan_Angle)),
            Ok);
         if not Ok then
            return;
         end if;
      end if;
      if (Cv / 2) mod 2 = 1 then
         Encode_Symbol
           (C.User_Data (Natural (C.Prev.User_Data)), S, Buf, Pos,
            Natural (P.User_Data), Ok);
         if not Ok then
            return;
         end if;
      end if;
      if Cv mod 2 = 1 then
         Encode_I16
           (C.Src_Bank, C.Src_I, S, Buf, Pos, C.Prev.Source_Id,
            P.Source_Id, Ok);
         if not Ok then
            return;
         end if;
      end if;
      D_Pat := Wrap_Sub (P.X, C.Prev.X);
      Diff := IDiff32 (Median_Of (C.Med_X (M)), D_Pat);
      Encode_Diff
        (C.X_Bank, C.X_I (X_Inst (N)), S, Buf, Pos, Diff, K_X, Ok);
      if not Ok then
         return;
      end if;
      D_New := ISum32 (Median_Of (C.Med_X (M)), Diff);
      Median_Insert (C.Med_X (M), D_New);
      D_Pat := Wrap_Sub (P.Y, C.Prev.Y);
      Diff := IDiff32 (Median_Of (C.Med_Y (M)), D_Pat);
      Encode_Diff
        (C.Y_Bank, C.Y_I (Y_Inst (K_X, N)), S, Buf, Pos, Diff, K_Y,
         Ok);
      if not Ok then
         return;
      end if;
      D_New := ISum32 (Median_Of (C.Med_Y (M)), Diff);
      Median_Insert (C.Med_Y (M), D_New);
      Diff := IDiff32 (C.Z_H (L), P.Z);
      Encode_Diff
        (C.Z_Bank, C.Z_I (Z_Inst (K_X, K_Y, N)), S, Buf, Pos, Diff,
         K_Y, Ok);
      if not Ok then
         return;
      end if;
      C.Z_H (L) := P.Z;
      C.Prev := P;
   end Encode_Next;

end Laz_Spot.Point10;
