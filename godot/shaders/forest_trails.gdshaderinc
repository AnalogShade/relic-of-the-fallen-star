// Generated from diagnostics/paths_20261021/routes.json. World X/Z coordinates.
float trail_distance(vec2 p) {
    float d=1000.0;
    // Gromm's narrow footpath opens onto a worn patch around the hearth.
    if (p.x >= 92.0 && p.x <= 104.0 && p.y >= -82.0 && p.y <= -54.0) {
        d = segment_distance(p,vec2(96,-58),vec2(97,-63));
        d = min(d,segment_distance(p,vec2(97,-63),vec2(100,-68)));
        d = min(d,segment_distance(p,vec2(100,-68),vec2(99,-73)));
        d = min(d,segment_distance(p,vec2(99,-73),vec2(100,-78)));
        d = min(d*1.65, length(p-vec2(98.8,-75.0))-0.95);
    }
    // Width <= 2.68 m, falloff 0.30 m and edge noise <= 0.88 m.
    // Only distances below 3.86 m can affect the soil. Bounds include 4 m
    // on all sides of each group, applied after the world-space warp.
    // Stream crossing and cave approach; matches ForestTrails.SEGMENTS.
    if (p.x >= -8.0 && p.x <= 36.0 && p.y >= -33.0 && p.y <= 8.0) {
        d=min(d,segment_distance(p,vec2(-4.000,-2.000),vec2(1.000,-3.000)));
        d=min(d,segment_distance(p,vec2(1.000,-3.000),vec2(1.000,0.000)));
        d=min(d,segment_distance(p,vec2(1.000,0.000),vec2(2.000,2.000)));
        d=min(d,segment_distance(p,vec2(2.000,2.000),vec2(6.000,3.000)));
        d=min(d,segment_distance(p,vec2(6.000,3.000),vec2(12.000,4.000)));
        d=min(d,segment_distance(p,vec2(12.000,4.000),vec2(20.000,3.000)));
        d=min(d,segment_distance(p,vec2(20.000,3.000),vec2(27.000,3.000)));
        d=min(d,segment_distance(p,vec2(27.000,3.000),vec2(31.000,-2.000)));
        d=min(d,segment_distance(p,vec2(31.000,-2.000),vec2(31.000,-9.000)));
        d=min(d,segment_distance(p,vec2(31.000,-9.000),vec2(30.000,-16.000)));
        d=min(d,segment_distance(p,vec2(30.000,-16.000),vec2(28.000,-22.000)));
        d=min(d,segment_distance(p,vec2(28.000,-22.000),vec2(28.000,-27.000)));
        d=min(d,segment_distance(p,vec2(28.000,-27.000),vec2(32.000,-29.000)));
    }
    if (p.x >= -179.0 && p.x <= -92.0 && p.y >= -56.0 && p.y <= -4.0) {
        d=min(d,segment_distance(p,vec2(-96.000,-8.000),vec2(-115.000,-15.000)));
        d=min(d,segment_distance(p,vec2(-115.000,-15.000),vec2(-138.000,-18.000)));
        d=min(d,segment_distance(p,vec2(-138.000,-18.000),vec2(-156.000,-13.000)));
        d=min(d,segment_distance(p,vec2(-156.000,-13.000),vec2(-175.000,-8.100)));
        d=min(d,segment_distance(p,vec2(-125.000,-16.000),vec2(-140.000,-32.000)));
        d=min(d,segment_distance(p,vec2(-140.000,-32.000),vec2(-158.000,-52.000)));
    }
    if (p.x >= -196.0 && p.x <= -154.0 && p.y >= -106.0 && p.y <= -48.0) {
        d=min(d,segment_distance(p,vec2(-158.000,-52.000),vec2(-175.000,-75.000)));
        d=min(d,segment_distance(p,vec2(-175.000,-75.000),vec2(-192.000,-102.000)));
    }
    if (p.x >= -229.0 && p.x <= -188.0 && p.y >= -189.0 && p.y <= -98.0) {
        d=min(d,segment_distance(p,vec2(-192.000,-102.000),vec2(-208.000,-130.000)));
        d=min(d,segment_distance(p,vec2(-208.000,-130.000),vec2(-218.000,-158.000)));
        d=min(d,segment_distance(p,vec2(-218.000,-158.000),vec2(-225.000,-185.000)));
    }
    if (p.x >= -72.0 && p.x <= -3.0 && p.y >= -5.0 && p.y <= 51.0) {
        d=min(d,segment_distance(p,vec2(-7.000,12.000),vec2(-13.000,8.000)));
        d=min(d,segment_distance(p,vec2(-13.000,8.000),vec2(-22.000,3.000)));
        d=min(d,segment_distance(p,vec2(-22.000,3.000),vec2(-31.000,-1.000)));
        d=min(d,segment_distance(p,vec2(-31.000,-1.000),vec2(-41.000,0.000)));
        d=min(d,segment_distance(p,vec2(-56.000,5.000),vec2(-61.000,18.000)));
        d=min(d,segment_distance(p,vec2(-61.000,18.000),vec2(-68.000,31.000)));
        d=min(d,segment_distance(p,vec2(-68.000,31.000),vec2(-55.000,47.000)));
    }
    if (p.x >= -59.0 && p.x <= -27.0 && p.y >= -67.0 && p.y <= 68.0) {
        d=min(d,segment_distance(p,vec2(-55.000,47.000),vec2(-44.000,64.000)));
        d=min(d,segment_distance(p,vec2(-31.000,-21.000),vec2(-42.000,-30.000)));
        d=min(d,segment_distance(p,vec2(-42.000,-30.000),vec2(-49.000,-47.000)));
        d=min(d,segment_distance(p,vec2(-49.000,-47.000),vec2(-45.000,-63.000)));
    }
    if (p.x >= -49.0 && p.x <= 46.0 && p.y >= -85.0 && p.y <= -2.0) {
        d=min(d,segment_distance(p,vec2(-45.000,-63.000),vec2(-35.000,-81.000)));
        d=min(d,segment_distance(p,vec2(31.000,-9.000),vec2(42.000,-6.000)));
    }
    if (p.x >= 24.0 && p.x <= 65.0 && p.y >= -58.0 && p.y <= 52.0) {
        d=min(d,segment_distance(p,vec2(42.000,-6.000),vec2(53.000,0.000)));
        d=min(d,segment_distance(p,vec2(53.000,0.000),vec2(61.000,15.000)));
        d=min(d,segment_distance(p,vec2(61.000,15.000),vec2(60.000,34.000)));
        d=min(d,segment_distance(p,vec2(60.000,34.000),vec2(49.000,48.000)));
        d=min(d,segment_distance(p,vec2(32.000,-29.000),vec2(43.000,-35.000)));
        d=min(d,segment_distance(p,vec2(43.000,-35.000),vec2(40.000,-36.000)));
        d=min(d,segment_distance(p,vec2(40.000,-36.000),vec2(37.000,-39.000)));
        d=min(d,segment_distance(p,vec2(37.000,-39.000),vec2(34.000,-43.000)));
        d=min(d,segment_distance(p,vec2(34.000,-43.000),vec2(32.000,-47.000)));
        d=min(d,segment_distance(p,vec2(32.000,-47.000),vec2(32.000,-51.000)));
        d=min(d,segment_distance(p,vec2(32.000,-51.000),vec2(28.000,-54.000)));
    }
    if (p.x >= 11.0 && p.x <= 54.0 && p.y >= -63.0 && p.y <= -34.0) {
        d=min(d,segment_distance(p,vec2(28.000,-54.000),vec2(23.000,-54.000)));
        d=min(d,segment_distance(p,vec2(23.000,-54.000),vec2(19.000,-53.000)));
        d=min(d,segment_distance(p,vec2(19.000,-53.000),vec2(15.000,-53.000)));
        d=min(d,segment_distance(p,vec2(15.000,-53.000),vec2(15.000,-56.000)));
        d=min(d,segment_distance(p,vec2(15.000,-56.000),vec2(17.000,-56.000)));
        d=min(d,segment_distance(p,vec2(37.000,-39.000),vec2(39.500,-41.000)));
        d=min(d,segment_distance(p,vec2(39.500,-41.000),vec2(37.000,-43.000)));
        d=min(d,segment_distance(p,vec2(37.000,-43.000),vec2(38.000,-46.000)));
        d=min(d,segment_distance(p,vec2(38.000,-46.000),vec2(39.420,-48.260)));
        d=min(d,segment_distance(p,vec2(39.500,-41.000),vec2(42.000,-39.000)));
        d=min(d,segment_distance(p,vec2(42.000,-39.000),vec2(46.000,-38.000)));
        d=min(d,segment_distance(p,vec2(46.000,-38.000),vec2(48.000,-42.000)));
        d=min(d,segment_distance(p,vec2(48.000,-42.000),vec2(49.000,-47.000)));
        d=min(d,segment_distance(p,vec2(49.000,-47.000),vec2(50.000,-59.000)));
    }
    if (p.x >= -16.0 && p.x <= 65.0 && p.y >= -70.0 && p.y <= 39.0) {
        d=min(d,segment_distance(p,vec2(50.000,-59.000),vec2(61.000,-66.000)));
        d=min(d,segment_distance(p,vec2(-7.000,23.000),vec2(-12.000,35.000)));
    }
    if (p.x >= -27.0 && p.x <= -8.0 && p.y >= 31.0 && p.y <= 86.0) {
        d=min(d,segment_distance(p,vec2(-12.000,35.000),vec2(-15.000,48.000)));
        d=min(d,segment_distance(p,vec2(-15.000,48.000),vec2(-21.000,63.000)));
        d=min(d,segment_distance(p,vec2(-21.000,63.000),vec2(-23.000,82.000)));
    }
    if (p.x >= 7.0 && p.x <= 26.0 && p.y >= -103.0 && p.y <= -35.0) {
        d=min(d,segment_distance(p,vec2(11.000,-39.000),vec2(14.000,-51.000)));
        d=min(d,segment_distance(p,vec2(14.000,-51.000),vec2(18.000,-66.000)));
        d=min(d,segment_distance(p,vec2(18.000,-66.000),vec2(16.000,-80.000)));
        d=min(d,segment_distance(p,vec2(16.000,-80.000),vec2(22.000,-99.000)));
    }
    if (p.x >= -35.0 && p.x <= -18.0 && p.y >= -25.0 && p.y <= 7.0) {
        d=min(d,segment_distance(p,vec2(-22.000,3.000),vec2(-26.000,-7.000)));
        d=min(d,segment_distance(p,vec2(-26.000,-7.000),vec2(-31.000,-21.000)));
    }
    if (p.x >= 57.0 && p.x <= 188.0 && p.y >= -85.0 && p.y <= -54.0) {
        d=min(d,segment_distance(p,vec2(61.000,-66.000),vec2(80.000,-59.000)));
        d=min(d,segment_distance(p,vec2(80.000,-59.000),vec2(96.000,-58.000)));
        d=min(d,segment_distance(p,vec2(96.000,-58.000),vec2(111.000,-64.000)));
        d=min(d,segment_distance(p,vec2(111.000,-64.000),vec2(128.000,-77.000)));
        d=min(d,segment_distance(p,vec2(128.000,-77.000),vec2(145.000,-81.000)));
        d=min(d,segment_distance(p,vec2(145.000,-81.000),vec2(162.000,-72.000)));
        d=min(d,segment_distance(p,vec2(162.000,-72.000),vec2(184.000,-62.000)));
    }
    if (p.x >= 18.0 && p.x <= 221.0 && p.y >= -116.0 && p.y <= -58.0) {
        d=min(d,segment_distance(p,vec2(184.000,-62.000),vec2(217.000,-66.000)));
        d=min(d,segment_distance(p,vec2(22.000,-99.000),vec2(22.000,-112.000)));
    }
    if (p.x >= 18.0 && p.x <= 107.0 && p.y >= -152.0 && p.y <= -108.0) {
        d=min(d,segment_distance(p,vec2(22.000,-112.000),vec2(30.000,-128.000)));
        d=min(d,segment_distance(p,vec2(30.000,-128.000),vec2(48.000,-143.000)));
        d=min(d,segment_distance(p,vec2(48.000,-143.000),vec2(74.000,-148.000)));
        d=min(d,segment_distance(p,vec2(74.000,-148.000),vec2(103.000,-145.000)));
    }
    if (p.x >= 99.0 && p.x <= 215.0 && p.y >= -149.0 && p.y <= -128.0) {
        d=min(d,segment_distance(p,vec2(103.000,-145.000),vec2(132.000,-139.000)));
        d=min(d,segment_distance(p,vec2(132.000,-139.000),vec2(164.000,-133.000)));
        d=min(d,segment_distance(p,vec2(164.000,-133.000),vec2(211.000,-132.000)));
    }
    if (p.x >= 11.0 && p.x <= 46.0 && p.y >= -246.0 && p.y <= -124.0) {
        d=min(d,segment_distance(p,vec2(30.000,-128.000),vec2(34.000,-158.000)));
        d=min(d,segment_distance(p,vec2(34.000,-158.000),vec2(37.000,-184.000)));
        d=min(d,segment_distance(p,vec2(37.000,-184.000),vec2(36.000,-213.000)));
        d=min(d,segment_distance(p,vec2(36.000,-213.000),vec2(42.000,-231.000)));
        d=min(d,segment_distance(p,vec2(42.000,-231.000),vec2(15.000,-242.000)));
    }
    if (p.x >= -60.0 && p.x <= 19.0 && p.y >= -246.0 && p.y <= 9.0) {
        d=min(d,segment_distance(p,vec2(15.000,-242.000),vec2(-26.000,-217.000)));
        d=min(d,segment_distance(p,vec2(-56.000,5.000),vec2(-56.000,3.800)));
    }
    if (p.x >= -100.0 && p.x <= -6.0 && p.y >= -12.0 && p.y <= 28.0) {
        d=min(d,segment_distance(p,vec2(-41.000,0.000),vec2(-43.000,6.000)));
        d=min(d,segment_distance(p,vec2(-43.000,6.000),vec2(-46.000,12.000)));
        d=min(d,segment_distance(p,vec2(-46.000,12.000),vec2(-50.000,14.000)));
        d=min(d,segment_distance(p,vec2(-50.000,14.000),vec2(-54.000,11.000)));
        d=min(d,segment_distance(p,vec2(-54.000,11.000),vec2(-56.000,7.000)));
        d=min(d,segment_distance(p,vec2(-56.000,7.000),vec2(-56.000,5.000)));
        d=min(d,segment_distance(p,vec2(-61.000,18.000),vec2(-68.000,24.000)));
        d=min(d,segment_distance(p,vec2(-68.000,24.000),vec2(-77.000,21.000)));
        d=min(d,segment_distance(p,vec2(-77.000,21.000),vec2(-85.000,12.000)));
        d=min(d,segment_distance(p,vec2(-85.000,12.000),vec2(-91.000,1.000)));
        d=min(d,segment_distance(p,vec2(-91.000,1.000),vec2(-96.000,-8.000)));
        d=min(d,segment_distance(p,vec2(-22.000,3.000),vec2(-18.000,2.000)));
        d=min(d,segment_distance(p,vec2(-18.000,2.000),vec2(-14.000,1.000)));
        d=min(d,segment_distance(p,vec2(-14.000,1.000),vec2(-10.000,0.000)));
    }
    if (p.x >= -29.0 && p.x <= 0.0 && p.y >= -6.0 && p.y <= 110.0) {
        d=min(d,segment_distance(p,vec2(-10.000,0.000),vec2(-7.000,-1.000)));
        d=min(d,segment_distance(p,vec2(-7.000,-1.000),vec2(-4.000,-2.000)));
        d=min(d,segment_distance(p,vec2(-4.000,-2.000),vec2(-4.500,3.000)));
        d=min(d,segment_distance(p,vec2(-4.500,3.000),vec2(-5.500,8.000)));
        d=min(d,segment_distance(p,vec2(-5.500,8.000),vec2(-7.000,12.000)));
        d=min(d,segment_distance(p,vec2(-7.000,12.000),vec2(-6.000,16.000)));
        d=min(d,segment_distance(p,vec2(-6.000,16.000),vec2(-7.000,23.000)));
        d=min(d,segment_distance(p,vec2(-23.000,82.000),vec2(-25.000,94.000)));
        d=min(d,segment_distance(p,vec2(-25.000,94.000),vec2(-25.000,106.000)));
    }
    // Spur path to the castle plains farmhouse, millstone awning, and wheat field entrance.
    if (p.x >= -164.0 && p.x <= -151.2 && p.y >= -17.0 && p.y <= 15.5) {
        d=min(d,segment_distance(p,vec2(-156.000,-13.000),vec2(-158.500,-4.500)));
        d=min(d,segment_distance(p,vec2(-158.500,-4.500),vec2(-160.000,2.800)));
        d=min(d,segment_distance(p,vec2(-160.000,2.800),vec2(-157.500,8.200)));
        d=min(d,segment_distance(p,vec2(-157.500,8.200),vec2(-155.200,11.500)));
    }
    // Grand circular caravan route (stream bridge approaches, west forest link,
    // castle bridgehead curve, Foret Malefique -> North Desert -> Oasis).
    if (p.x >= -30.0 && p.x <= 22.0 && p.y >= -74.0 && p.y <= 16.0) {
        d=min(d,segment_distance(p,vec2(17.000,-70.000),vec2(18.000,-54.000)));
        d=min(d,segment_distance(p,vec2(18.000,-54.000),vec2(18.000,-34.000)));
        d=min(d,segment_distance(p,vec2(18.000,-34.000),vec2(18.000,-16.000)));
        d=min(d,segment_distance(p,vec2(18.000,-16.000),vec2(15.500,-3.000)));
        d=min(d,segment_distance(p,vec2(15.500,-3.000),vec2(9.000,2.000)));
        d=min(d,segment_distance(p,vec2(9.000,2.000),vec2(6.000,2.000)));
        d=min(d,segment_distance(p,vec2(-6.200,2.000),vec2(-10.500,2.800)));
        d=min(d,segment_distance(p,vec2(-10.500,2.800),vec2(-18.500,5.000)));
        d=min(d,segment_distance(p,vec2(-18.500,5.000),vec2(-26.000,12.000)));
    }
    if (p.x >= -72.0 && p.x <= -22.0 && p.y >= 8.0 && p.y <= 28.0) {
        d=min(d,segment_distance(p,vec2(-26.000,12.000),vec2(-36.000,19.000)));
        d=min(d,segment_distance(p,vec2(-36.000,19.000),vec2(-50.000,23.000)));
        d=min(d,segment_distance(p,vec2(-50.000,23.000),vec2(-68.000,24.000)));
    }
    if (p.x >= -173.5 && p.x <= -154.0 && p.y >= -54.0 && p.y <= -6.5) {
        d=min(d,segment_distance(p,vec2(-165.000,-10.500),vec2(-169.500,-16.000)));
        d=min(d,segment_distance(p,vec2(-169.500,-16.000),vec2(-165.000,-30.000)));
        d=min(d,segment_distance(p,vec2(-165.000,-30.000),vec2(-158.000,-50.000)));
    }
    if (p.x >= -228.0 && p.x <= -148.0 && p.y >= -230.0 && p.y <= -182.0) {
        d=min(d,segment_distance(p,vec2(-224.000,-186.000),vec2(-212.000,-214.000)));
        d=min(d,segment_distance(p,vec2(-212.000,-214.000),vec2(-186.000,-226.000)));
        d=min(d,segment_distance(p,vec2(-186.000,-226.000),vec2(-152.000,-222.000)));
    }
    if (p.x >= -156.0 && p.x <= 0.0 && p.y >= -238.0 && p.y <= -213.0) {
        d=min(d,segment_distance(p,vec2(-152.000,-222.000),vec2(-118.000,-220.000)));
        d=min(d,segment_distance(p,vec2(-118.000,-220.000),vec2(-84.000,-224.000)));
        d=min(d,segment_distance(p,vec2(-84.000,-224.000),vec2(-50.000,-220.000)));
        d=min(d,segment_distance(p,vec2(-50.000,-220.000),vec2(-26.000,-217.000)));
        d=min(d,segment_distance(p,vec2(-26.000,-217.000),vec2(-4.000,-234.000)));
    }
    if (p.x >= -8.0 && p.x <= 46.0 && p.y >= -246.0 && p.y <= -176.0) {
        d=min(d,segment_distance(p,vec2(-4.000,-234.000),vec2(16.000,-242.000)));
        d=min(d,segment_distance(p,vec2(42.000,-231.000),vec2(42.000,-206.000)));
        d=min(d,segment_distance(p,vec2(42.000,-206.000),vec2(38.000,-180.000)));
    }
    if (p.x >= 13.0 && p.x <= 33.0 && p.y >= -134.0 && p.y <= -66.0) {
        d=min(d,segment_distance(p,vec2(29.000,-130.000),vec2(20.000,-118.000)));
        d=min(d,segment_distance(p,vec2(20.000,-118.000),vec2(22.000,-104.000)));
        d=min(d,segment_distance(p,vec2(22.000,-104.000),vec2(19.000,-86.000)));
        d=min(d,segment_distance(p,vec2(19.000,-86.000),vec2(17.000,-70.000)));
    }
    return d;
}
