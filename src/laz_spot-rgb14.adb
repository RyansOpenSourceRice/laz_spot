package body Laz_Spot.Rgb14
  with SPARK_Mode => On
is

    procedure Init_Context
      (C : out Rgb14_Context; First : Rgb_Triple;
       Lead_Ctx : Natural := 0)
    is
    begin
       C.Ctx := [others => <>];
       C.Used := [others => False];
       C.Cur := Lead_Ctx;
       C.First := First;
       Rgb.Init_Context (C.Ctx (Lead_Ctx), First);
       C.Used (Lead_Ctx) := True;
    end Init_Context;

   --  Resolve the working context for Pt_Ctx, applying the 12.2
   --  copy/quirk rules. Sets Use_Ctx and, for the quirk path,
   --  Quirk_From (the context that owns the predictors and takes
   --  the result back).
   procedure Enter
     (C : in out Rgb14_Context; Pt_Ctx : Natural;
      Use_Ctx : out Natural; Quirk_From : out Natural;
      Quirk : out Boolean)
     with Pre => Pt_Ctx <= 3,
          Post => Use_Ctx <= 3 and then Quirk_From <= 3
   is
   begin
      Use_Ctx := Pt_Ctx;
      Quirk_From := Pt_Ctx;
      Quirk := False;
      if Pt_Ctx /= C.Cur or else not C.Used (Pt_Ctx) then
         if not C.Used (Pt_Ctx) then
            if C.Used (C.Cur) then
               declare
                  F : constant Rgb_Triple := C.Ctx (C.Cur).Prev;
               begin
                  Rgb.Init_Context (C.Ctx (Pt_Ctx), F);
               end;
            else
               Rgb.Init_Context (C.Ctx (Pt_Ctx), C.First);
            end if;
            C.Used (Pt_Ctx) := True;
         else
            Quirk := True;
            Quirk_From := C.Cur;
         end if;
      end if;
   end Enter;

   procedure Decode_Next
     (C : in out Rgb14_Context; Pt_Ctx : Natural; S : in out Stream;
      Buf : Byte_Buffer; Pos : in out Natural;
      V : out Rgb_Triple; Ok : in out Boolean)
   is
       Use_Ctx    : Natural := Pt_Ctx;
       Quirk_From : Natural := Pt_Ctx;
       Quirk      : Boolean := False;
    begin
       V := C.First;
       if not Ok then
          return;
       end if;
       Enter (C, Pt_Ctx, Use_Ctx, Quirk_From, Quirk);
        if Quirk then
           --  R1 12.2: borrow predictors from the old context, write
           --  the result back to the old context, new keeps its saved item.
           declare
              Saved : constant Rgb_Triple := C.Ctx (Use_Ctx).Prev;
           begin
              C.Ctx (Use_Ctx).Prev := C.Ctx (Quirk_From).Prev;
              Rgb.Decode_Next (C.Ctx (Use_Ctx), S, Buf, Pos, V, Ok);
              if not Ok then
                 return;
              end if;
              C.Ctx (Quirk_From).Prev := V;
              C.Ctx (Use_Ctx).Prev := Saved;
           end;
      else
         Rgb.Decode_Next (C.Ctx (Use_Ctx), S, Buf, Pos, V, Ok);
         if not Ok then
            return;
         end if;
      end if;
      if Ok then
         C.Cur := Pt_Ctx;
      end if;
   end Decode_Next;

   procedure Encode_Next
     (C : in out Rgb14_Context; Pt_Ctx : Natural; S : in out Stream;
      Buf : in out Byte_Buffer; Pos : in out Natural;
      V : Rgb_Triple; Ok : in out Boolean)
   is
       Use_Ctx    : Natural := Pt_Ctx;
       Quirk_From : Natural := Pt_Ctx;
       Quirk      : Boolean := False;
    begin
       if not Ok then
          return;
       end if;
       Enter (C, Pt_Ctx, Use_Ctx, Quirk_From, Quirk);
        if Quirk then
           declare
              Saved : constant Rgb_Triple := C.Ctx (Use_Ctx).Prev;
           begin
              C.Ctx (Use_Ctx).Prev := C.Ctx (Quirk_From).Prev;
              Rgb.Encode_Next (C.Ctx (Use_Ctx), S, Buf, Pos, V, Ok);
              if not Ok then
                 return;
              end if;
              C.Ctx (Quirk_From).Prev := V;
              C.Ctx (Use_Ctx).Prev := Saved;
           end;
      else
         Rgb.Encode_Next (C.Ctx (Use_Ctx), S, Buf, Pos, V, Ok);
         if not Ok then
            return;
         end if;
      end if;
      if Ok then
         C.Cur := Pt_Ctx;
      end if;
   end Encode_Next;

end Laz_Spot.Rgb14;
