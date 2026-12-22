using System.Collections.Generic;
using UnityEngine;

namespace Wealdfall
{
    public struct Strike { public float Damage, Poise; public Vector3 At, From; public Actor By; public bool Heavy, Bolt, Slow; }

    /// <summary>Anything that can be hurt: knights, walkers, giants and the things in between.</summary>
    public abstract class Actor : MonoBehaviour
    {
        public static readonly List<Actor> All = new List<Actor>();
        public string Title = ""; public float Hp = 1, Max = 1, Radius = .5f, Tall = 1.9f, Yaw; public bool Foe; public int Level = 1;
        public virtual bool Alive => Hp > 0;
        /// <summary>Can be struck right now. A warden inside a walker, or lying dead, cannot.</summary>
        public virtual bool Open => Alive;
        public virtual Vector3 Centre => transform.position + Vector3.up * Tall * .55f;
        protected Renderer[] skin; float flash; bool lit;

        protected virtual void OnEnable() { All.Add(this); }
        protected virtual void OnDisable() { All.Remove(this); }
        protected void Skin() { skin = GetComponentsInChildren<Renderer>(true); }
        protected void Flinch(float k = 1) { flash = k; }
        protected void Glint(float dt) { if (flash <= 0 && !lit) return; flash = Mathf.Max(0, flash - dt * 7); lit = flash > 0; Art.Flash(skin, flash); }

        public abstract void Hit(Strike s);
        /// <summary>Distance from a point on the ground to the nearest part a sword could reach.</summary>
        public virtual float Near(Vector3 p) => Flat(p, transform.position) - Radius;

        /// <summary>Strikes everyone of one side inside a circle or wedge.</summary>
        public static int Area(Vector3 at, float yaw, float arc, float radius, bool foes, Strike s)
        {
            int n = 0; for (int i = All.Count - 1; i >= 0; i--)
            {
                if (i >= All.Count) continue; var a = All[i]; if (a.Foe != foes || !a.Open || a == s.By) continue; float d = a.Near(at); if (d > radius) continue;
                if (arc < 360 && d > 0 && !InArc(at, yaw, arc, radius, a.transform.position, a.Radius)) continue; s.At = a.transform.position + Vector3.up * Mathf.Min(a.Tall * .5f, 6); a.Hit(s); n++;
            }
            return n;
        }

        /// <summary>Does a segment, thickened by r, touch this body?</summary>
        public virtual bool Struck(Vector3 a, Vector3 b, float r, out Vector3 at)
        {
            Vector3 foot = transform.position; int n = Mathf.Max(1, Mathf.CeilToInt(Tall / (Radius * 2)));
            for (int i = 0; i < n; i++) if (Touch(a, b, foot + Vector3.up * (Radius + (Tall - 2 * Radius) * (n == 1 ? .5f : i / (n - 1f))), Radius + r, out at)) return true;
            at = b; return false;
        }
        public static bool Touch(Vector3 a, Vector3 b, Vector3 c, float r, out Vector3 at)
        {
            Vector3 d = b - a, m = a - c; float dd = d.sqrMagnitude, mm = m.sqrMagnitude - r * r; at = a; if (mm <= 0) return true;
            if (dd < 1e-8f) return false; float md = Vector3.Dot(m, d), k = md * md - dd * mm; if (k < 0) return false;
            float t = (-md - Mathf.Sqrt(k)) / dd; if (t < 0 || t > 1) return false; at = a + d * t; return true;
        }
        /// <summary>Where this body presses the grass flat.</summary>
        public virtual int Tread(Vector4[] into, int k) { if (k < into.Length) { var p = transform.position; into[k++] = new Vector4(p.x, p.y, p.z, Radius + .5f); } return k; }

        public static float Flat(Vector3 a, Vector3 b) { a.x -= b.x; a.z -= b.z; return Mathf.Sqrt(a.x * a.x + a.z * a.z); }
        public static float Heading(Vector3 from, Vector3 to) => Mathf.Atan2(to.x - from.x, to.z - from.z) * Mathf.Rad2Deg;
        public Vector3 Fore => Quaternion.Euler(0, Yaw, 0) * Vector3.forward;
        /// <summary>Is a point inside a flat wedge in front of (or, with turn, behind) this body?</summary>
        public static bool InArc(Vector3 at, float yaw, float arc, float radius, Vector3 p, float pad) => Flat(at, p) < radius + pad && (arc >= 360 || Mathf.Abs(Mathf.DeltaAngle(yaw, Heading(at, p))) < arc * .5f + 6);
    }
}
