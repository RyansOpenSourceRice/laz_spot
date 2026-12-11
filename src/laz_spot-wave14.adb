package body Laz_Spot.Wave14
  with SPARK_Mode => On
is

   procedure Init_Context
     (C : out Wave14_Context; First : Packet;
      Lead_Ctx : Natural := 0)
   is
   begin
      for I in C.Ctx'Range loop
         Wave13.Init_Context (C.Ctx (I), First);
      end loop;
      C.Used := [others => False];
      C.Cur := Lead_Ctx;
      C.First := First;
      C.Used (Lead_Ctx) := True;
   end Init_Context;

    --  R1 12.2 quirk: on a switch to an already-used context the
    --  predictor packet is borrowed from the old context, but the Odt
    --  index, Last_Diff and all models stay with the new context.
    --  After processing, the result is stored back into the old
    --  context and the new context keeps its own packet.
    procedure Decode_Next
      (C : in out Wave14_Context; Pt_Ctx : Natural; S : in out Stream;
       Buf : Byte_Buffer; Pos : in out Natural;
       P : out Packet; Ok : in out Boolean)
    is
       Saved_Prev : Packet;
    begin
       P := C.First;
       if not Ok then
          return;
       end if;
        if not C.Used (Pt_Ctx) then
           if C.Used (C.Cur) then
              declare
                 F : constant Packet := C.Ctx (C.Cur).Prev;
              begin
                 Wave13.Init_Context (C.Ctx (Pt_Ctx), F);
              end;
           else
              declare
                 F : constant Packet := C.First;
              begin
                 Wave13.Init_Context (C.Ctx (Pt_Ctx), F);
              end;
           end if;
           C.Used (Pt_Ctx) := True;
           Wave13.Decode_Next (C.Ctx (Pt_Ctx), S, Buf, Pos, P, Ok);
        elsif Pt_Ctx /= C.Cur then
           Saved_Prev := C.Ctx (Pt_Ctx).Prev;
            C.Ctx (Pt_Ctx).Prev := C.Ctx (C.Cur).Prev;
            Wave13.Decode_Next (C.Ctx (Pt_Ctx), S, Buf, Pos, P, Ok);
            if not Ok then
               return;
            end if;
            C.Ctx (C.Cur).Prev := P;
           C.Ctx (Pt_Ctx).Prev := Saved_Prev;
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
    begin
       if not Ok then
          return;
       end if;
       if not C.Used (Pt_Ctx) then
          if C.Used (C.Cur) then
             declare
                F : constant Packet := C.Ctx (C.Cur).Prev;
             begin
                Wave13.Init_Context (C.Ctx (Pt_Ctx), F);
             end;
          else
             declare
                F : constant Packet := C.First;
             begin
                Wave13.Init_Context (C.Ctx (Pt_Ctx), F);
             end;
          end if;
          C.Used (Pt_Ctx) := True;
          Wave13.Encode_Next (C.Ctx (Pt_Ctx), S, Buf, Pos, P, Ok);
       elsif Pt_Ctx /= C.Cur then
          Saved_Prev := C.Ctx (Pt_Ctx).Prev;
          C.Ctx (Pt_Ctx).Prev := C.Ctx (C.Cur).Prev;
          Wave13.Encode_Next (C.Ctx (Pt_Ctx), S, Buf, Pos, P, Ok);
          if not Ok then
             return;
          end if;
          C.Ctx (C.Cur).Prev := P;
          C.Ctx (Pt_Ctx).Prev := Saved_Prev;
      else
         Wave13.Encode_Next (C.Ctx (Pt_Ctx), S, Buf, Pos, P, Ok);
      end if;
      if Ok then
         C.Cur := Pt_Ctx;
      end if;
   end Encode_Next;

end Laz_Spot.Wave14;
