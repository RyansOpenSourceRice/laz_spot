package body Laz_Spot.RgbNir14
  with SPARK_Mode => On
is

   function Lo (V : Unsigned_16) return Unsigned_8 is
     (Unsigned_8 (V and 16#FF#));

   function Hi (V : Unsigned_16) return Unsigned_8 is
     (Unsigned_8 (Shift_Right (V, 8)));

    function Assemble (Low, High : Unsigned_8) return Unsigned_16 is
      (Shift_Left (Unsigned_16 (High), 8) or Unsigned_16 (Low));

    procedure Init_One
      (C : in out RgbNir14_Context; Pt_Ctx : Natural;
       Rgb_Source : Rgb_Triple; Nir_Source : Unsigned_16)
      with Pre => Pt_Ctx <= 3;

    procedure Init_Context
      (C : out RgbNir14_Context; First_Rgb : Rgb_Triple;
       First_Nir : Unsigned_16; Lead_Ctx : Natural := 0)
    is
    begin
       C.Rgb := [others => <>];
       C.Nir := [others => <>];
       C.Used := [others => False];
       C.Cur := Lead_Ctx;
       C.First_Rgb := First_Rgb;
       C.First_Nir := First_Nir;
       Init_One (C, Lead_Ctx, First_Rgb, First_Nir);
    end Init_Context;

   procedure Init_One
     (C : in out RgbNir14_Context; Pt_Ctx : Natural;
      Rgb_Source : Rgb_Triple; Nir_Source : Unsigned_16)
   is
   begin
      Rgb.Init_Context (C.Rgb (Pt_Ctx), Rgb_Source);
      Init_Symbols (C.Nir (Pt_Ctx).Changed, 4);
      Init_Symbols (C.Nir (Pt_Ctx).Lo, 256);
      Init_Symbols (C.Nir (Pt_Ctx).Hi, 256);
      C.Nir (Pt_Ctx).Prev := Nir_Source;
      C.Used (Pt_Ctx) := True;
   end Init_One;

   procedure Decode_Nir
     (Nc : in out Nir_Codecs; S : in out Stream;
      Buf : Byte_Buffer; Pos : in out Natural;
      V : out Unsigned_16; Ok : in out Boolean)
     with Pre => Buf'First = 0 and then Buf'Last < Natural'Last
   is
      Cv  : Natural := 0;
      Sym : Natural := 0;
      L, H : Unsigned_8 := 0;
   begin
      V := Nc.Prev;
      if not Ok then
         return;
      end if;
      Decode_Symbol (Nc.Changed, S, Buf, Pos, Cv, Ok);
      if not Ok then
         return;
      end if;
      L := Lo (Nc.Prev);
      H := Hi (Nc.Prev);
      if (Cv mod 2) = 1 then
         Decode_Symbol (Nc.Lo, S, Buf, Pos, Sym, Ok);
         if not Ok then
            return;
         end if;
         L := L + Unsigned_8 (Sym);
      end if;
      if ((Cv / 2) mod 2) = 1 then
         Decode_Symbol (Nc.Hi, S, Buf, Pos, Sym, Ok);
         if not Ok then
            return;
         end if;
         H := H + Unsigned_8 (Sym);
      end if;
      V := Assemble (L, H);
      Nc.Prev := V;
   end Decode_Nir;

   procedure Encode_Nir
     (Nc : in out Nir_Codecs; S : in out Stream;
      Buf : in out Byte_Buffer; Pos : in out Natural;
      V : Unsigned_16; Ok : in out Boolean)
     with Pre => Buf'First = 0 and then Buf'Last < Natural'Last
   is
      Cv : Natural := 0;
   begin
      if not Ok then
         return;
      end if;
      if Lo (V) /= Lo (Nc.Prev) then
         Cv := Cv + 1;
      end if;
      if Hi (V) /= Hi (Nc.Prev) then
         Cv := Cv + 2;
      end if;
      Encode_Symbol (Nc.Changed, S, Buf, Pos, Cv, Ok);
      if not Ok then
         return;
      end if;
      if (Cv mod 2) = 1 then
         Encode_Symbol
           (Nc.Lo, S, Buf, Pos, Natural (Lo (V) - Lo (Nc.Prev)),
            Ok);
         if not Ok then
            return;
         end if;
      end if;
      if ((Cv / 2) mod 2) = 1 then
         Encode_Symbol
           (Nc.Hi, S, Buf, Pos, Natural (Hi (V) - Hi (Nc.Prev)),
            Ok);
         if not Ok then
            return;
         end if;
      end if;
      Nc.Prev := V;
   end Encode_Nir;

   procedure Decode_Next
     (C : in out RgbNir14_Context; Pt_Ctx : Natural;
      S_Rgb, S_Nir : in out Stream;
      Buf_Rgb, Buf_Nir : Byte_Buffer;
      Pos_Rgb, Pos_Nir : in out Natural;
      V : out Rgb_Triple; Nir : out Unsigned_16;
      Ok : in out Boolean)
    is
    begin
       V := C.First_Rgb;
       Nir := C.First_Nir;
       if not Ok then
          return;
       end if;
       if Pt_Ctx /= C.Cur or else not C.Used (Pt_Ctx) then
          if not C.Used (Pt_Ctx) then
             declare
                Src_Rgb : constant Rgb_Triple :=
                  (if C.Used (C.Cur) then C.Rgb (C.Cur).Prev
                   else C.First_Rgb);
                Src_Nir : constant Unsigned_16 :=
                  (if C.Used (C.Cur) then C.Nir (C.Cur).Prev
                   else C.First_Nir);
             begin
                Init_One (C, Pt_Ctx, Src_Rgb, Src_Nir);
             end;
             Rgb.Decode_Next
               (C.Rgb (Pt_Ctx), S_Rgb, Buf_Rgb, Pos_Rgb, V, Ok);
             if not Ok then
                return;
             end if;
             Decode_Nir
               (C.Nir (Pt_Ctx), S_Nir, Buf_Nir, Pos_Nir, Nir, Ok);
           else
              --  R1 12.2: borrow from old context, write result back
              --  to old context, new context keeps its saved item.
              declare
                 Saved_Rgb : constant Rgb_Triple :=
                   C.Rgb (Pt_Ctx).Prev;
                 Saved_Nir : constant Unsigned_16 :=
                   C.Nir (Pt_Ctx).Prev;
              begin
                 C.Rgb (Pt_Ctx).Prev := C.Rgb (C.Cur).Prev;
                 C.Nir (Pt_Ctx).Prev := C.Nir (C.Cur).Prev;
                 Rgb.Decode_Next
                   (C.Rgb (Pt_Ctx), S_Rgb, Buf_Rgb, Pos_Rgb, V, Ok);
                 if not Ok then
                    return;
                 end if;
                 Decode_Nir
                   (C.Nir (Pt_Ctx), S_Nir, Buf_Nir, Pos_Nir, Nir, Ok);
                 if not Ok then
                    return;
                 end if;
                 C.Rgb (C.Cur).Prev := V;
                 C.Nir (C.Cur).Prev := Nir;
                 C.Rgb (Pt_Ctx).Prev := Saved_Rgb;
                 C.Nir (Pt_Ctx).Prev := Saved_Nir;
              end;
          end if;
      else
         Rgb.Decode_Next
           (C.Rgb (Pt_Ctx), S_Rgb, Buf_Rgb, Pos_Rgb, V, Ok);
         if not Ok then
            return;
         end if;
         Decode_Nir
           (C.Nir (Pt_Ctx), S_Nir, Buf_Nir, Pos_Nir, Nir, Ok);
      end if;
      if Ok then
         C.Cur := Pt_Ctx;
      end if;
   end Decode_Next;

   procedure Encode_Next
     (C : in out RgbNir14_Context; Pt_Ctx : Natural;
      S_Rgb, S_Nir : in out Stream;
      Buf_Rgb, Buf_Nir : in out Byte_Buffer;
      Pos_Rgb, Pos_Nir : in out Natural;
      V : Rgb_Triple; Nir : Unsigned_16; Ok : in out Boolean)
    is
    begin
       if not Ok then
          return;
       end if;
       if Pt_Ctx /= C.Cur or else not C.Used (Pt_Ctx) then
          if not C.Used (Pt_Ctx) then
             declare
                Src_Rgb : constant Rgb_Triple :=
                  (if C.Used (C.Cur) then C.Rgb (C.Cur).Prev
                   else C.First_Rgb);
                Src_Nir : constant Unsigned_16 :=
                  (if C.Used (C.Cur) then C.Nir (C.Cur).Prev
                   else C.First_Nir);
             begin
                Init_One (C, Pt_Ctx, Src_Rgb, Src_Nir);
             end;
             Rgb.Encode_Next
               (C.Rgb (Pt_Ctx), S_Rgb, Buf_Rgb, Pos_Rgb, V, Ok);
             if not Ok then
                return;
             end if;
             Encode_Nir
               (C.Nir (Pt_Ctx), S_Nir, Buf_Nir, Pos_Nir, Nir, Ok);
           else
              declare
                 Saved_Rgb : constant Rgb_Triple :=
                   C.Rgb (Pt_Ctx).Prev;
                 Saved_Nir : constant Unsigned_16 :=
                   C.Nir (Pt_Ctx).Prev;
              begin
                 C.Rgb (Pt_Ctx).Prev := C.Rgb (C.Cur).Prev;
                 C.Nir (Pt_Ctx).Prev := C.Nir (C.Cur).Prev;
                 Rgb.Encode_Next
                   (C.Rgb (Pt_Ctx), S_Rgb, Buf_Rgb, Pos_Rgb, V, Ok);
                 if not Ok then
                    return;
                 end if;
                 Encode_Nir
                   (C.Nir (Pt_Ctx), S_Nir, Buf_Nir, Pos_Nir, Nir, Ok);
                 if not Ok then
                    return;
                 end if;
                 C.Rgb (C.Cur).Prev := V;
                 C.Nir (C.Cur).Prev := Nir;
                 C.Rgb (Pt_Ctx).Prev := Saved_Rgb;
                 C.Nir (Pt_Ctx).Prev := Saved_Nir;
              end;
          end if;
      else
         Rgb.Encode_Next
           (C.Rgb (Pt_Ctx), S_Rgb, Buf_Rgb, Pos_Rgb, V, Ok);
         if not Ok then
            return;
         end if;
         Encode_Nir
           (C.Nir (Pt_Ctx), S_Nir, Buf_Nir, Pos_Nir, Nir, Ok);
      end if;
      if Ok then
         C.Cur := Pt_Ctx;
      end if;
   end Encode_Next;

end Laz_Spot.RgbNir14;
