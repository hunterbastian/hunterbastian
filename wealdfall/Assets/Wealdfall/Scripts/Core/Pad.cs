using System.Collections.Generic;
using UnityEngine;

namespace Wealdfall
{
    public enum Verb { Strike, Guard, Heavy, Skill, Dodge, Sprint, Use, Mend, Lock, Map, Menu, Chat, Count }

    /// <summary>One set of verbs, fed by keyboard and mouse or by touch.</summary>
    public static class Pad
    {
        public sealed class Button { public Verb Verb; public string Label; public Rect Area; public bool Shown = true; public int Finger = -1; }

        public static Vector2 Move, Look; public static bool Touching; public static float Sensitivity = 1;
        /// <summary>Set by the HUD while a menu or the chat box owns the input.</summary>
        public static bool Captured;
        /// <summary>Touch buttons in screen pixels, origin bottom left. Laid out by the HUD.</summary>
        public static readonly List<Button> Buttons = new List<Button>();
        public static Vector2 StickFrom, StickAt; public static bool StickOn;
        static readonly bool[] held = new bool[(int)Verb.Count], was = new bool[(int)Verb.Count];
        static int stick = -1, look = -1; static bool sprintTouch;

        public static bool Held(Verb v) => held[(int)v] && !Captured;
        public static bool Down(Verb v) => held[(int)v] && !was[(int)v] && (!Captured || v == Verb.Menu || v == Verb.Map);

        public static void Tick()
        {
            for (int i = 0; i < held.Length; i++) { was[i] = held[i]; held[i] = false; }
            Move = Look = Vector2.zero;
            if (Input.touchCount > 0) Touching = true;
            else if (Input.anyKeyDown && !Application.isMobilePlatform) Touching = false;
            if (Touching) Fingers(); else Keys();
            Move = Vector2.ClampMagnitude(Move, 1); if (Captured) { Move = Look = Vector2.zero; }
        }

        static void Keys()
        {
            float A(KeyCode a, KeyCode b, KeyCode c, KeyCode d) => (Input.GetKey(a) || Input.GetKey(b) ? 1 : 0) - (Input.GetKey(c) || Input.GetKey(d) ? 1 : 0);
            Move = new Vector2(A(KeyCode.D, KeyCode.RightArrow, KeyCode.A, KeyCode.LeftArrow), A(KeyCode.W, KeyCode.UpArrow, KeyCode.S, KeyCode.DownArrow));
            if (Cursor.lockState == CursorLockMode.Locked) Look = new Vector2(Input.GetAxisRaw("Mouse X"), Input.GetAxisRaw("Mouse Y")) * (2.2f * Sensitivity);
            void K(Verb v, bool on) => held[(int)v] |= on;
            bool mouse = Cursor.lockState == CursorLockMode.Locked;
            K(Verb.Strike, mouse && Input.GetMouseButton(0)); K(Verb.Guard, mouse && Input.GetMouseButton(1)); K(Verb.Heavy, Input.GetKey(KeyCode.Q)); K(Verb.Skill, Input.GetKey(KeyCode.E));
            K(Verb.Dodge, Input.GetKey(KeyCode.Space)); K(Verb.Sprint, Input.GetKey(KeyCode.LeftShift)); K(Verb.Use, Input.GetKey(KeyCode.F)); K(Verb.Mend, Input.GetKey(KeyCode.R));
            K(Verb.Lock, Input.GetKey(KeyCode.Tab) || mouse && Input.GetMouseButton(2)); K(Verb.Map, Input.GetKey(KeyCode.M)); K(Verb.Menu, Input.GetKey(KeyCode.Escape)); K(Verb.Chat, Input.GetKey(KeyCode.Return));
        }

        static void Fingers()
        {
            float unit = Screen.height * .13f; bool stickSeen = false, lookSeen = false;
            foreach (var b in Buttons) { bool seen = false; if (b.Finger >= 0) foreach (var t in Input.touches) if (t.fingerId == b.Finger && t.phase != TouchPhase.Ended && t.phase != TouchPhase.Canceled) seen = true; if (!seen) b.Finger = -1; }
            foreach (var t in Input.touches)
            {
                bool over = t.phase == TouchPhase.Ended || t.phase == TouchPhase.Canceled;
                if (t.phase == TouchPhase.Began && !Captured)
                {
                    bool taken = false; foreach (var b in Buttons) if (b.Shown && b.Area.Contains(t.position)) { b.Finger = t.fingerId; taken = true; break; }
                    if (!taken) { if (t.position.x < Screen.width * .42f && stick < 0) { stick = t.fingerId; StickFrom = StickAt = t.position; } else if (look < 0) look = t.fingerId; }
                }
                if (t.fingerId == stick && !over) { stickSeen = true; StickAt = t.position; Move = (StickAt - StickFrom) / unit; sprintTouch = Move.magnitude > 1.35f; }
                bool onButton = false; foreach (var b in Buttons) if (b.Finger == t.fingerId && !over) { held[(int)b.Verb] = true; onButton = b.Verb == Verb.Strike || b.Verb == Verb.Guard; }
                if (t.fingerId == look && !over) { lookSeen = true; Look += t.deltaPosition * (110f / Screen.height * Sensitivity * .45f); }
                else if (onButton) Look += t.deltaPosition * (110f / Screen.height * Sensitivity * .45f); // aim while holding fire
            }
            if (!stickSeen) { stick = -1; sprintTouch = false; } if (!lookSeen) look = -1; StickOn = stickSeen; held[(int)Verb.Sprint] |= sprintTouch;
        }
    }
}
