package body Laz_Spot.Wave14
  with SPARK_Mode => On
is

   procedure Init_Context (C : out Wave14_Context; First : Packet) is
   begin
      C.Used := [others => False];
      C.Cur := 0;
      C.First := First;
   end Init_Context;

   procedure Decode_Next
     (C : in out Wave14_Context; Pt_Ctx : Natural; S : in out Stream;
      Buf : Byte_Buffer; Pos : in out Natural;
      P : out Packet; Ok : in out Boolean)
   is
      Saved_Prev : Packet;
      Saved_Odt  : Natural := 0;
   begin
      P := C.First;
      if not Ok then
         return;
      end if;
      if not C.Used (Pt_Ctx) then
         if C.Used (C.Cur) then
            Wave13.Init_Context (C.Ctx (Pt_Ctx), C.Ctx (C.Cur).Prev);
         else
            Wave13.Init_Context (C.Ctx (Pt_Ctx), C.First);
         end if;
         C.Used (Pt_Ctx) := True;
         Wave13.Decode_Next (C.Ctx (Pt_Ctx), S, Buf, Pos, P, Ok);
      elsif Pt_Ctx /= C.Cur then
         Saved_Prev := C.Ctx (Pt_Ctx).Prev;
         Saved_Odt := C.Ctx (Pt_Ctx).Prev_Odt;
         C.Ctx (Pt_Ctx).Prev := C.Ctx (C.Cur).Prev;
         C.Ctx (Pt_Ctx).Prev_Odt := C.Ctx (C.Cur).Prev_Odt;
         Wave13.Decode_Next (C.Ctx (Pt_Ctx), S, Buf, Pos, P, Ok);
         if not Ok then
            return;
         end if;
         C.Ctx (C.Cur).Prev := P;
         C.Ctx (C.Cur).Prev_Odt := C.Ctx (Pt_Ctx).Prev_Odt;
         C.Ctx (Pt_Ctx).Prev := Saved_Prev;
         C.Ctx (Pt_Ctx).Prev_Odt := Saved_Odt;
      else
         Wave13.Decode_Next (C.Ctx (Pt_Ctx), S, Buf, Pos, P, Ok);
      end if;
      if Ok then
         C.Cur := Pt_Ctx;
      end if;
   end Decode_Next;

   procedure Encode_Next
     (C : in out Wave14_Context; Pt_Ctx : Natural; S : in out Stream;
      Buf : in out Byte_Buffer; Pos : in out Natural;
      P : Packet; Ok : in out Boolean)
   is
      Saved_Prev : Packet;
      Saved_Odt  : Natural := 0;
   begin
      if not Ok then
         return;
      end if;
      if not C.Used (Pt_Ctx) then
         if C.Used (C.Cur) then
            Wave13.Init_Context (C.Ctx (Pt_Ctx), C.Ctx (C.Cur).Prev);
         else
            Wave13.Init_Context (C.Ctx (Pt_Ctx), C.First);
         end if;
         C.Used (Pt_Ctx) := True;
         Wave13.Encode_Next (C.Ctx (Pt_Ctx), S, Buf, Pos, P, Ok);
      elsif Pt_Ctx /= C.Cur then
         Saved_Prev := C.Ctx (Pt_Ctx).Prev;
         Saved_Odt := C.Ctx (Pt_Ctx).Prev_Odt;
         C.Ctx (Pt_Ctx).Prev := C.Ctx (C.Cur).Prev;
         C.Ctx (Pt_Ctx).Prev_Odt := C.Ctx (C.Cur).Prev_Odt;
         Wave13.Encode_Next (C.Ctx (Pt_Ctx), S, Buf, Pos, P, Ok);
         if not Ok then
            return;
         end if;
         C.Ctx (C.Cur).Prev := P;
         C.Ctx (C.Cur).Prev_Odt := C.Ctx (Pt_Ctx).Prev_Odt;
         C.Ctx (Pt_Ctx).Prev := Saved_Prev;
         C.Ctx (Pt_Ctx).Prev_Odt := Saved_Odt;
      else
         Wave13.Encode_Next (C.Ctx (Pt_Ctx), S, Buf, Pos, P, Ok);
      end if;
      if Ok then
         C.Cur := Pt_Ctx;
      end if;
   end Encode_Next;

end Laz_Spot.Wave14;
