// Writes ob/spin_tables.lua from the openballistics-data crate (v0.13.0).
// Needs the OpenBallistics Rust crates `openballistics` and
// `openballistics-data`: cargo run --bin spin_tables > ob/spin_tables.lua
use openballistics::drag::Interpolation;
use openballistics::estimation::spin73::{Spin73Coefficient, Spin73Geometry, estimate_coefficients};
use openballistics::stability::CoefficientTable;
use openballistics_data::{Coefficient, ReferenceProjectile};

fn list(name: &str, t: &CoefficientTable) {
    let points: Vec<String> = t.points().map(|(m, c)| format!("{{{m:?},{c:?}}}")).collect();
    println!("    {name} = {{ {} }},", points.join(", "));
}

fn main() {
    println!("-- Measured spin data of four bullets, generated from the OpenBallistics");
    println!("-- Rust source v0.13.0 (MPL-2.0) by tests/refgen/spin_tables.rs. Do not edit by hand.");
    println!("-- ix, iy: moments of inertia over mass x diameter^2. diameter: m. length: calibres. Tables: (Mach, coefficient).");
    println!("-- overturning, lift, ix, iy, length: spark-range measurements, R. L. McCoy, BRL-MR-3733 (1988)");
    println!("-- (.30 match bullets) and BRL-MR-3810 (1990) (.50 ball).");
    println!("-- damping: SPIN-73 estimate from the bullet's shape, R. H. Whyte, Picatinny Arsenal TR 4588 (1973).");
    println!("return {{");
    for r in [
        ReferenceProjectile::Sierra168International,
        ReferenceProjectile::M118Match,
        ReferenceProjectile::Sierra190Matchking,
        ReferenceProjectile::BallM33,
    ] {
        let p = r.physical_characteristics();
        let shape = r.external_shape();
        let d = p.reference_diameter();
        let md2 = p.mass().kilograms() * d.meters() * d.meters();
        let geometry = Spin73Geometry::new(
            d,
            shape.total_length_calibers(),
            shape.nose_length_calibers(),
            p.center_of_gravity_from_nose_calibers(&shape),
        )
        .unwrap()
        .with_boattail(shape.boattail_length_calibers())
        .unwrap();
        let damping = estimate_coefficients(&geometry)
            .coefficient_table(Spin73Coefficient::SpinDamping, Interpolation::Linear)
            .unwrap();
        println!("  {{");
        println!("    name = \"{}\",", r.name());
        println!("    diameter = {:?},", d.meters());
        println!("    length = {:?},", shape.total_length_calibers());
        println!("    ix = {:.17e},", p.axial_moment_of_inertia().kilogram_square_meters() / md2);
        println!("    iy = {:.17e},", p.transverse_moment_of_inertia().kilogram_square_meters() / md2);
        list("overturning", &r.coefficient_table(Coefficient::OverturningMoment).unwrap());
        list("lift", &r.coefficient_table(Coefficient::LiftForce).unwrap());
        list("damping", &damping);
        println!("  }},");
    }
    println!("}}");
}
