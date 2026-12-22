using System;
using UnityEngine;

namespace Wealdfall
{
    /// <summary>Two-bone inverse kinematics: given a hip and an ankle, where does the knee go?</summary>
    public static class Ik
    {
        /// <param name="pole">Direction the knee bends towards.</param>
        /// <param name="end">The ankle, pulled back to within reach if the target was too far.</param>
        public static Vector3 Knee(Vector3 hip, Vector3 target, float upper, float lower, Vector3 pole, out Vector3 end, out Vector3 bend)
        {
            Vector3 d = target - hip; float len = d.magnitude;
            Vector3 dir = len > 1e-4f ? d / len : new Vector3(0, -1, 0);
            len = Mathf.Clamp(len, Math.Abs(upper - lower) + .02f, (upper + lower) * .998f);
            end = hip + dir * len;
            float cos = Mathf.Clamp((upper * upper + len * len - lower * lower) / (2 * upper * len), -1, 1), sin = (float)Math.Sqrt(1 - cos * cos);
            bend = (pole - dir * Vector3.Dot(pole, dir)).normalized;
            if (bend.sqrMagnitude < .5f) bend = Vector3.Cross(dir, new Vector3(1, 0, 0)).normalized;
            return hip + dir * (upper * cos) + bend * (upper * sin);
        }
    }
}
