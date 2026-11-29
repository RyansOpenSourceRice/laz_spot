package body Laz_Spot.Byte14
  with SPARK_Mode => On
is

   procedure Init_Context (C : out Byte14_Context; First : Byte_Buffer) is
   begin
      C.Used := [others => False];
      C.Cur := 0;
      C.First := First;
   end Init_Context;

   function Prev_Of (C : Byte14_Context; Idx : Natural) return Byte_Buffer is
     (case Idx is
         when 0 => C.Ctx.C0.Prev,
         when 1 => C.Ctx.C1.Prev,
         when 2 => C.Ctx.C2.Prev,
         when others => C.Ctx.C3.Prev);

   procedure Set_Prev
     (C : in out Byte14_Context; Idx : Natural; V : Byte_Buffer)
   is
   begin
      case Idx is
         when 0 =>
            C.Ctx.C0.Prev := V;
         when 1 =>
            C.Ctx.C1.Prev := V;
         when 2 =>
            C.Ctx.C2.Prev := V;
         when others =>
            C.Ctx.C3.Prev := V;
      end case;
   end Set_Prev;

   procedure Init_One
     (C : in out Byte14_Context; Idx : Natural; First : Byte_Buffer)
   is
   begin
      case Idx is
         when 0 =>
            Byte_Item.Init_Context (C.Ctx.C0, First);
         when 1 =>
            Byte_Item.Init_Context (C.Ctx.C1, First);
         when 2 =>
            Byte_Item.Init_Context (C.Ctx.C2, First);
         when others =>
            Byte_Item.Init_Context (C.Ctx.C3, First);
      end case;
      C.Used (Idx) := True;
   end Init_One;

   procedure Decode_One
     (C : in out Byte14_Context; Idx : Natural; S : in out Stream;
      Buf : Byte_Buffer; Pos : in out Natural;
      V : out Byte_Buffer; Ok : in out Boolean)
   is
   begin
      case Idx is
         when 0 =>
            Byte_Item.Decode_Next (C.Ctx.C0, S, Buf, Pos, V, Ok);
         when 1 =>
            Byte_Item.Decode_Next (C.Ctx.C1, S, Buf, Pos, V, Ok);
         when 2 =>
            Byte_Item.Decode_Next (C.Ctx.C2, S, Buf, Pos, V, Ok);
         when others =>
            Byte_Item.Decode_Next (C.Ctx.C3, S, Buf, Pos, V, Ok);
      end case;
   end Decode_One;

   procedure Encode_One
     (C : in out Byte14_Context; Idx : Natural; S : in out Stream;
      Buf : in out Byte_Buffer; Pos : in out Natural;
      V : Byte_Buffer; Ok : in out Boolean)
   is
   begin
      case Idx is
         when 0 =>
            Byte_Item.Encode_Next (C.Ctx.C0, S, Buf, Pos, V, Ok);
         when 1 =>
            Byte_Item.Encode_Next (C.Ctx.C1, S, Buf, Pos, V, Ok);
         when 2 =>
            Byte_Item.Encode_Next (C.Ctx.C2, S, Buf, Pos, V, Ok);
         when others =>
            Byte_Item.Encode_Next (C.Ctx.C3, S, Buf, Pos, V, Ok);
      end case;
   end Encode_One;

   procedure Decode_Next
     (C : in out Byte14_Context; Pt_Ctx : Natural; S : in out Stream;
      Buf : Byte_Buffer; Pos : in out Natural;
      V : out Byte_Buffer; Ok : in out Boolean)
   is
      Saved : Byte_Buffer (1 .. C.Count) := [others => 0];
   begin
      V := C.First;
      if not Ok then
         return;
      end if;
      if not C.Used (Pt_Ctx) then
         declare
            Source : constant Byte_Buffer (1 .. C.Count) :=
              (if C.Used (C.Cur) then Prev_Of (C, C.Cur)
               else C.First);
         begin
            Init_One (C, Pt_Ctx, Source);
         end;
         Decode_One (C, Pt_Ctx, S, Buf, Pos, V, Ok);
      elsif Pt_Ctx /= C.Cur then
         Saved := Prev_Of (C, Pt_Ctx);
         Set_Prev (C, Pt_Ctx, Prev_Of (C, C.Cur));
         Decode_One (C, Pt_Ctx, S, Buf, Pos, V, Ok);
         if not Ok then
            return;
         end if;
         Set_Prev (C, C.Cur, V);
         Set_Prev (C, Pt_Ctx, Saved);
      else
         Decode_One (C, Pt_Ctx, S, Buf, Pos, V, Ok);
      end if;
      if Ok then
         C.Cur := Pt_Ctx;
      end if;
   end Decode_Next;

   procedure Encode_Next
     (C : in out Byte14_Context; Pt_Ctx : Natural; S : in out Stream;
      Buf : in out Byte_Buffer; Pos : in out Natural;
      V : Byte_Buffer; Ok : in out Boolean)
   is
      Saved : Byte_Buffer (1 .. C.Count) := [others => 0];
   begin
      if not Ok then
         return;
      end if;
      if not C.Used (Pt_Ctx) then
         declare
            Source : constant Byte_Buffer (1 .. C.Count) :=
              (if C.Used (C.Cur) then Prev_Of (C, C.Cur)
               else C.First);
         begin
            Init_One (C, Pt_Ctx, Source);
         end;
         Encode_One (C, Pt_Ctx, S, Buf, Pos, V, Ok);
      elsif Pt_Ctx /= C.Cur then
         Saved := Prev_Of (C, Pt_Ctx);
         Set_Prev (C, Pt_Ctx, Prev_Of (C, C.Cur));
         Encode_One (C, Pt_Ctx, S, Buf, Pos, V, Ok);
         if not Ok then
            return;
         end if;
         Set_Prev (C, C.Cur, V);
         Set_Prev (C, Pt_Ctx, Saved);
      else
         Encode_One (C, Pt_Ctx, S, Buf, Pos, V, Ok);
      end if;
      if Ok then
         C.Cur := Pt_Ctx;
      end if;
   end Encode_Next;

end Laz_Spot.Byte14;
