// Local, freestanding C++ motion kernel. Game outcomes stay in Dart.
// The single JS import keeps the wasm small (no libc/libm toolchain needed).
extern "C" __attribute__((import_module("math"), import_name("sin")))
double sine(double radians);

namespace {
struct Pose {
  float rise, sway, hunch, twist, neck, leftThigh, rightThigh;
  float leftKnee, rightKnee, leftArm, rightArm, reach;
  float lean, jaw, stagger;
};
Pose pose;

float positive(float value) { return value > 0.f ? value : 0.f; }
float smooth(float t) {
  if (t <= 0.f) return 0.f;
  if (t >= 1.f) return 1.f;
  return t * t * (3.f - 2.f * t);
}
float wave(float radians) { return static_cast<float>(sine(radians)); }
}  // namespace

// One synchronous call per visible rig. Values are read before the next call.
// Clock comes from Battle.elapsed; pausing does not advance any joints.
extern "C" const Pose* sample(float clock, unsigned id, int kind,
                               float contact, float health, float hit) {
  const bool crawling = kind == 1;
  const bool heavy = kind == 2;
  const float seed = (id * 2654435761u >> 16) / 65536.f;
  const float pace = (crawling ? 11.5f : heavy ? 5.1f : 7.4f)
                     * (.88f + .22f * seed);
  const float phase = clock * pace + seed * 6.2831853f;
  const float step = wave(phase + .13f * wave(phase));
  const float lift = wave(phase * 2.f - 1.4f);
  const float fall = 1.f - health;
  const bool stopped = contact >= 0;
  const float weight = stopped ? .08f : 1.f;
  const float swing = step * weight * (heavy ? .34f : .53f);
  // Contact is normalized by the authoritative attack interval. Draw back,
  // then extend over the timer wrap, when Battle actually changes tower HP.
  const float wind = stopped ? smooth((contact - .38f) / .29f)
                              * (1.f - smooth((contact - .77f) / .18f)) : 0.f;
  const float strike = stopped ? smooth((contact - .76f) / .22f)
                              + 1.f - smooth(contact / .21f) : 0.f;
  const float reach = stopped ? smooth((contact - .42f) / .3f)
                             + 1.f - smooth(contact / .21f) : 0.f;
  const float stagger = hit > 0.f ? smooth(hit) * (heavy ? .62f : 1.f) : 0.f;
  const float side = (id & 1) ? 1.f : -1.f;

  // Uneven knee lift, counter-rotating shoulders, a late head roll and
  // a planted lean when reaching the station instead of marching in place.
  pose.rise = .026f * weight * lift - .07f * strike + .055f * wind
              - .045f * stagger;
  pose.sway = .045f * weight * step + .025f * fall + side * .075f * wind;
  pose.hunch = (crawling ? 1.09f : heavy ? .20f : .34f) +
               .12f * fall + .06f * wave(phase - .5f)
               + .41f * strike - .32f * wind - .46f * stagger;
  pose.twist = .18f * step * weight +
               side * (.46f * wind - .25f * strike - .28f * stagger);
  pose.neck = -.18f + .15f * wave(phase - .8f) + .08f * seed - side * .4f * stagger;
  pose.leftThigh = swing + (crawling ? .61f : .09f);
  pose.rightThigh = -.86f * swing + (crawling ? .61f : .09f);
  pose.leftKnee = .18f + weight * .56f * positive(wave(phase - 1.1f));
  pose.rightKnee = .2f + weight * .50f * positive(-wave(phase - 1.1f));
  const float liftArm = heavy ? 1.7f : crawling ? 1.45f : 1.33f;
  pose.leftArm = (crawling ? .34f : .86f) - .53f * swing
                 + liftArm * wind + .39f * strike - .51f * stagger;
  pose.rightArm = (crawling ? .40f : 1.14f) + .46f * swing
                  + (heavy ? 1.5f : .51f) * wind + .18f * strike + .57f * stagger;
  pose.reach = reach;
  pose.lean = (crawling ? .27f : .16f) * strike - .11f * wind - .15f * stagger;
  pose.jaw = .18f + .55f * reach + .27f * stagger;
  pose.stagger = stagger;
  return &pose;
}
