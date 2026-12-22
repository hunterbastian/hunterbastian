using UnityEngine;

namespace Wealdfall
{
    /// <summary>Third-person camera for knight and walker, with lock-on and a slow orbit behind the title.</summary>
    public sealed class CameraRig : MonoBehaviour
    {
        public static CameraRig I; public static float Yaw, Pitch = 12; public Camera Cam; static float shake;
        public static Vector3 Flat(Vector2 m) => Quaternion.Euler(0, Yaw, 0) * new Vector3(m.x, 0, m.y);
        /// <summary>Where the player is aiming: the first foe under the crosshair, or a point on the ground far ahead.</summary>
        public static Vector3 Aim; public static Actor AimedAt;
        float dist = 8, fov = 58; Vector3 focus;

        public static CameraRig Build()
        {
            var g = new GameObject("Camera") { tag = "MainCamera" }; I = g.AddComponent<CameraRig>(); I.Cam = g.AddComponent<Camera>(); g.AddComponent<AudioListener>(); g.AddComponent<Grade>();
            I.Cam.nearClipPlane = .15f; I.Cam.farClipPlane = 3200; I.Cam.allowHDR = true; I.Cam.allowMSAA = true; I.Cam.clearFlags = CameraClearFlags.Skybox;
            var far = new float[32]; far[March.TreeLayer] = 620; I.Cam.layerCullDistances = far; return I;
        }
        public static void Shake(float amount, Vector3 at) { if (I != null) shake = Mathf.Max(shake, amount * Mathf.Clamp01(1.2f - Vector3.Distance(at, I.transform.position) / 130)); }
        public static void Face(float yaw) { Yaw = yaw; Pitch = 10; if (I != null) I.focus = Vector3.zero; }

        public void Tick(float dt)
        {
            if (!Game.Playing)
            {
                float a = Time.unscaledTime * .035f + 2.1f; Vector3 c = Land.On(6, -30, 7); var p = c + new Vector3(Mathf.Sin(a) * 50, 7, Mathf.Cos(a) * 50); p.y = Mathf.Max(p.y, Land.Height(p.x, p.z) + 3);
                transform.position = p; transform.rotation = Quaternion.LookRotation(c + Vector3.up * 5 - p); Cam.fieldOfView = 52; return;
            }
            bool up = Game.Piloting; var w = Game.Mount; var lockOn = Game.You.Lock;
            if (lockOn != null)
            {
                Vector3 d = lockOn.Centre - focus; float wantYaw = Mathf.Atan2(d.x, d.z) * Mathf.Rad2Deg, flat = new Vector2(d.x, d.z).magnitude, wantPitch = Mathf.Clamp(-Mathf.Atan2(d.y, flat) * Mathf.Rad2Deg * .6f + (up ? 5 : 9), -28, 40);
                Yaw = Mathf.LerpAngle(Yaw, wantYaw, 1 - Mathf.Exp(-7 * dt)); Pitch = Mathf.Lerp(Pitch, wantPitch, 1 - Mathf.Exp(-6 * dt));
            }
            else { Yaw += Pad.Look.x; Pitch = Mathf.Clamp(Pitch - Pad.Look.y, up ? -30 : -35, 62); }
            Vector3 want = up ? w.transform.position + Vector3.up * (w.Spec.Clearance + w.Spec.Height * .20f) : Game.You.transform.position + Vector3.up * 1.75f;
            focus = focus == Vector3.zero || (focus - want).sqrMagnitude > 900 ? want : Vector3.Lerp(focus, want, 1 - Mathf.Exp((up ? -9 : -16) * dt));
            float wide = up ? 13 + w.Spec.Height * .72f : 5.2f, near = lockOn is Giant && !up ? 3 : 0;
            dist = Mathf.Lerp(dist, wide + near + (up ? w.Speed * .12f : 0), 1 - Mathf.Exp(-4 * dt)); fov = Mathf.Lerp(fov, up ? 60 + w.Speed * .28f : 60, 1 - Mathf.Exp(-4 * dt));
            var q = Quaternion.Euler(Pitch, Yaw, 0); Vector3 side = q * Vector3.right * (up ? 2 + w.Spec.Radius * 1.55f : .55f), at = focus + side - q * Vector3.forward * dist;
            for (int i = 1; i <= 6; i++) { Vector3 s = focus + side + (at - focus - side) * (i / 6f); float g = Mathf.Max(Land.Height(s.x, s.z), Land.Water) + (up ? 2.6f : .7f); if (s.y < g) { at.y += (g - s.y) * 6f / i * (i / 6f); } }
            shake = Mathf.Max(0, shake - dt * 1.6f); float t = Time.time * 31;
            transform.position = at + new Vector3(Mathf.Sin(t), Mathf.Sin(t * 1.3f), Mathf.Sin(t * .7f)) * (shake * shake * .5f);
            transform.rotation = q * Quaternion.Euler(0, 0, Mathf.Sin(t * 1.1f) * shake * 1.2f); Cam.fieldOfView = fov;

            Vector3 f = transform.forward, from = transform.position + f * dist; AimedAt = null; float best = 260;
            foreach (var a in Actor.All) if (a.Foe && a.Alive && a.Struck(from, from + f * best, up ? 1.2f : .4f, out Vector3 hit)) { float d = Vector3.Distance(from, hit); if (d < best) { best = d; AimedAt = a; Aim = hit; } }
            if (AimedAt == null) { Aim = from + f * 180; for (float d = 0; d < 180; d += 3) { Vector3 p = from + f * d; if (p.y < Land.Height(p.x, p.z)) { Aim = p; break; } } }
        }
    }
}
