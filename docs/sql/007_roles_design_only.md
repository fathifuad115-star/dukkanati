# Roles (design only — no SQL until approved)
Needs: `shop_members(owner, member_id, role)` + RLS on every table checking `owner = auth.uid() OR exists(member with required role)`,
and RPCs rechecking role server-side. The app currently assumes owner = auth.uid(). Changing RLS affects every existing
policy, so it must be tested on a database copy first. The UI must never be the only enforcement.
