# Gear locker and livelier skiers

**Goal:** players come in as their own Roblox avatar and choose what they ski in.

## What was decided

- Everything is open from the first visit. Nothing is earned, bought or locked.
- Three tiers: Bronze, Silver, Gold. They are three levels of finish, not of speed, so the
  leaderboards stay fair. (Tiers are the owner's call; looks-only is the builder's reading.)
- The avatar is never edited: no clothing, hair, face, body or accessory changes. Gear is
  added on top.
- Five slots: skis, poles, goggles, helmet, backpack. Skis are always worn while skiing;
  every other slot can be empty.
- Starter set: Larch skis, poles and goggles. Helmet and pack start empty, because they
  can clash with big hair and back accessories. Goggles start up on the forehead.
- No real brands or logos.

## Approaches

1. **Each client builds the gear itself (chosen).** The server only shares a short string
   per player. Detailed meshes, no network cost, instant changes in the locker.
2. Server builds it, as the plain skis were. Simple, but meshes made while the game runs
   cannot be relied on to reach every client, so it would stay plain boxes.
3. Roblox accessories uploaded to the catalogue. Best fitting, but needs uploads and
   approval outside this project, and it edits the avatar's own description.

## Pieces

| File | Job |
| --- | --- |
| `shared/GearCatalog` | Items, tiers, starter set; turns a loadout into a string and back, dropping anything unknown |
| `shared/Body` | Rider height and gear fit for R15 and R6 bodies of any scale |
| `client/Shape` | Sheets, tubes and rounded boxes for meshes |
| `client/GearModels` | One mesh template per item, painted; plain parts when meshes are not allowed |
| `client/SkierGear` | Puts gear on every skier this client can see |
| `client/SkierPose` | Pole plants, arms out in the air, wobble, cheer, R6 bodies |
| `client/LockerScreen` | The screen |
| `client/Wardrobe` | Your choice, sent to the server at most every 0.4 s |
| `server/Locker` | Checks, shares and saves loadouts |

## What the tests must prove

- Every slot has all three tiers; names and ids are unique; a loadout survives the round trip.
- Junk from a client or an old save (wrong type, unknown id, huge string) never sticks.
- A failed load never overwrites a save; a change made before the load finishes wins.
- Every mesh is centred, faces outward, and is light enough for 20 skiers.
- Gear fits small, large and R6 bodies; soles sit on the skis in every pose.
- Without mesh permission, every item still shows as plain parts.
- Gear changes touch only the slot that changed, and never the avatar's own parts.
- The locker screen fits a phone and a desktop, and every button works.
