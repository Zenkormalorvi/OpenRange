// Writes tests/reference_rust.txt. Built against OpenBallistics v0.13.0 with the
// crates `openballistics` and `openballistics-data`.
use openballistics::atmosphere::{Humidity, SiteAtmosphere, SiteConditions};
use openballistics::drag::{DragModel, G1Drag, G7Drag, Interpolation};
use openballistics::effects::EarthRotation;
use openballistics::estimation::spin73::{Spin73Coefficient, Spin73Geometry, estimate_coefficients};
use openballistics::stability::Twist;
use openballistics::trajectory::{BallisticCoefficient, Model, Projectile, RangeSegmentedWind, Shot, Wind, YawOfRepose, ZeroOffset};
use openballistics::units::*;
use openballistics_data::ReferenceProjectile;

fn atm(alt: f64, p: f64, t: f64, h: f64) -> SiteAtmosphere {
    SiteAtmosphere::new(SiteConditions::new(
        Length::from_meters(alt), Pressure::from_pascals(p), Temperature::from_kelvin(t), Humidity::Relative(h))).unwrap()
}
fn ms(v: f64) -> Velocity { Velocity::from_meters_per_second(v) }
fn wind(d: f64, v: f64, c: f64) -> Wind { Wind::new(ms(d), ms(v), ms(c)) }

fn print(case: &str, pts: &[openballistics::trajectory::TrajectoryPoint]) {
    for p in pts {
        println!("{} {:.17e} {:.17e} {:.17e} {:.17e} {:.17e}", case, p.range.meters(),
            p.height_above_line_of_sight.meters(), p.windage.meters(), p.time.seconds(), p.velocity.meters_per_second());
    }
}

fn main() {
    // Drag spot values.
    for m in [0.05, 0.5, 0.9, 0.95, 1.0, 1.05, 1.2, 2.0, 3.3, 5.0] {
        println!("cdG7 {:.17e} {:.17e}", m, G7Drag::new().drag_coefficient(m).unwrap());
        println!("cdG1 {:.17e} {:.17e}", m, G1Drag::new().drag_coefficient(m).unwrap());
    }
    use openballistics::atmosphere::Atmosphere;
    let a = atm(1000.0, 89000.0, 298.15, 0.4);
    for alt in [500.0, 1000.0, 1050.0, 1300.0] {
        let air = a.air_at(Length::from_meters(alt)).unwrap();
        println!("air {:.17e} {:.17e} {:.17e}", alt, air.density.kilograms_per_cubic_meter(), air.speed_of_sound.meters_per_second());
    }
    let yd = |n: f64| Length::from_meters(n * 0.9144);
    // Case 1: 6.5 CM G7, site atmosphere, elevated bore.
    let r1: Vec<Length> = (0..=12).map(|i| yd(100.0 * i as f64)).collect();
    let p1 = Projectile::new(G7Drag::new(), BallisticCoefficient::new(ArealDensity::from_pounds_per_square_inch(0.326)).unwrap());
    let s1 = Shot::new(p1, a, ms(2710.0 * 0.3048))
        .with_elevation(Angle::from_milliradians(10.0)).with_muzzle_altitude(Length::from_meters(1000.0))
        .with_sight_height(Length::from_inches(1.75));
    print("c1", &s1.trajectory(&r1).unwrap());
    let z = s1.zero(yd(100.0), ZeroOffset::default()).unwrap();
    println!("z1 {:.17e} {:.17e}", z.elevation.radians(), z.windage.radians());
    // Case 2: .308 G1, cant, uphill, wind, Coriolis.
    let a2 = atm(0.0, 101325.0, 288.15, 0.0);
    let r2: Vec<Length> = (1..=10).map(|i| yd(100.0 * i as f64)).collect();
    let p2 = Projectile::new(G1Drag::new(), BallisticCoefficient::new(ArealDensity::from_pounds_per_square_inch(0.505)).unwrap());
    let s2 = Shot::new(p2, a2, ms(2600.0 * 0.3048))
        .with_elevation(Angle::from_milliradians(12.0))
        .with_windage(Angle::from_milliradians(0.5))
        .with_cant(Angle::from_degrees(2.0))
        .with_line_of_sight_angle(Angle::from_degrees(5.0))
        .with_sight_height(Length::from_inches(1.5))
        .with_earth_rotation(EarthRotation::new(Angle::from_degrees(45.0), Angle::from_degrees(90.0)).unwrap())
        .with_wind(wind(-2.0, 0.0, 4.47));
    print("c2", &s2.trajectory(&r2).unwrap());
    // Case 3: .338 G7, segmented wind.
    let a3 = atm(1500.0, 84000.0, 278.15, 0.8);
    let r3: Vec<Length> = (1..=16).map(|i| Length::from_meters(100.0 * i as f64)).collect();
    let p3 = Projectile::new(G7Drag::new(), BallisticCoefficient::new(ArealDensity::from_pounds_per_square_inch(0.381)).unwrap());
    let w3 = RangeSegmentedWind::new(&[
        (Length::from_meters(0.0), wind(0.0, 0.0, 3.0)),
        (Length::from_meters(250.0), wind(1.0, 0.0, -2.0)),
        (Length::from_meters(700.0), wind(-1.5, 0.3, 6.0)),
    ]).unwrap();
    let s3 = Shot::new(p3, a3, ms(2750.0 * 0.3048))
        .with_elevation(Angle::from_milliradians(18.0)).with_muzzle_altitude(Length::from_meters(1500.0))
        .with_sight_height(Length::from_inches(2.0))
        .with_wind(w3);
    print("c3", &s3.trajectory(&r3).unwrap());
    // Case 4: .22 LR G1 subsonic.
    let r4: Vec<Length> = (1..=6).map(|i| yd(50.0 * i as f64)).collect();
    let p4 = Projectile::new(G1Drag::new(), BallisticCoefficient::new(ArealDensity::from_pounds_per_square_inch(0.138)).unwrap());
    let s4 = Shot::new(p4, atm(300.0, 97000.0, 268.15, 0.5), ms(1070.0 * 0.3048))
        .with_elevation(Angle::from_milliradians(25.0)).with_muzzle_altitude(Length::from_meters(300.0))
        .with_sight_height(Length::from_inches(1.5))
        .with_wind(wind(0.0, 0.0, -2.0));
    print("c4", &s4.trajectory(&r4).unwrap());
    // Cases 5 and 6: the modified point-mass model (classical yaw of repose)
    // with the measured 168 gr match bullet, inside its Mach range.
    let bullet = ReferenceProjectile::Sierra168International;
    let physical = bullet.physical_characteristics();
    let shape = bullet.external_shape();
    let geometry = Spin73Geometry::new(physical.reference_diameter(), shape.total_length_calibers(),
        shape.nose_length_calibers(), physical.center_of_gravity_from_nose_calibers(&shape)).unwrap()
        .with_boattail(shape.boattail_length_calibers()).unwrap();
    let damping = estimate_coefficients(&geometry)
        .coefficient_table(Spin73Coefficient::SpinDamping, Interpolation::Linear).unwrap();
    let r5: Vec<Length> = (0..=8).map(|i| yd(100.0 * i as f64)).collect();
    let model = Model::ModifiedPointMass { yaw_of_repose: YawOfRepose::Classical };
    let spun = |twist: Twist| {
        let spin = bullet.spin_properties(twist).unwrap().with_spin_damping(damping.clone());
        Projectile::new(G7Drag::new(), BallisticCoefficient::new(ArealDensity::from_pounds_per_square_inch(0.243)).unwrap())
            .with_spin(spin)
    };
    let s5 = Shot::new(spun(Twist::right_hand(Length::from_inches(10.0)).unwrap()), a2, ms(2400.0 * 0.3048))
        .with_elevation(Angle::from_milliradians(8.0)).with_sight_height(Length::from_inches(1.6)).with_model(model);
    let points = s5.trajectory(&r5).unwrap();
    print("c5", &points);
    for p in &points {
        println!("s5 {:.17e} {:.17e}", p.spin_rate.unwrap().radians_per_second(), p.gyroscopic_stability.unwrap());
    }
    let s6 = Shot::new(spun(Twist::left_hand(Length::from_inches(12.0)).unwrap()), a2, ms(2400.0 * 0.3048))
        .with_elevation(Angle::from_milliradians(8.0)).with_sight_height(Length::from_inches(1.6))
        .with_cant(Angle::from_degrees(2.0)).with_line_of_sight_angle(Angle::from_degrees(-10.0))
        .with_earth_rotation(EarthRotation::new(Angle::from_degrees(45.0), Angle::from_degrees(90.0)).unwrap())
        .with_wind(wind(-2.0, 0.0, 4.47)).with_model(model);
    print("c6", &s6.trajectory(&r5).unwrap());
}
