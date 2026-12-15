// Local, freestanding C++ motion kernel. Game outcomes stay in Dart.
// The single JS import keeps the wasm small (no libc/libm toolchain needed).
extern "C" __attribute__((import_module("math"), import_name("sin")))
double sine(double radians);

namespace {
struct Pose {
  float rise, sway, hunch, twist, neck, leftThigh, rightThigh;
  float leftKnee, rightKnee, leftArm, rightArm, reach;
};
Pose pose;

float positive(float value) { return value > 0.f ? value : 0.f; }
float wave(float radians) { return static_cast<float>(sine(radians)); }
}  // namespace

// One synchronous call per visible rig. Values are read before the next call.
// Clock comes from Battle.elapsed; pausing does not advance any joints.
extern "C" const Pose* sample(float clock, unsigned id, int kind,
                               float contact, float health) {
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
  const float strain = stopped ? positive(wave(contact * 6.2831853f - 3.1f)) : 0.f;

  // Uneven knee lift, counter-rotating shoulders, a late head roll and
  // a planted lean when reaching the station instead of marching in place.
  pose.rise = .026f * weight * lift - .035f * strain;
  pose.sway = .045f * weight * step + .025f * fall;
  pose.hunch = (crawling ? 1.09f : heavy ? .20f : .34f) +
               .12f * fall + .06f * wave(phase - .5f) + .23f * strain;
  pose.twist = .18f * step * weight;
  pose.neck = -.18f + .15f * wave(phase - .8f) + .08f * seed;
  pose.leftThigh = swing + (crawling ? .61f : .09f);
  pose.rightThigh = -.86f * swing + (crawling ? .61f : .09f);
  pose.leftKnee = .18f + weight * .56f * positive(wave(phase - 1.1f));
  pose.rightKnee = .2f + weight * .50f * positive(-wave(phase - 1.1f));
  pose.leftArm = (crawling ? .34f : .86f) - .53f * swing + strain * .55f;
  pose.rightArm = (crawling ? .40f : 1.14f) + .46f * swing + strain * .39f;
  pose.reach = strain;
  return &pose;
}
