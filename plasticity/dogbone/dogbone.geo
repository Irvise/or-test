// 3D dog-bone tensile sample (mm), tension along X
Lg = 60;    // total length
Wg = 20;    // grip width
Wt = 10;    // gauge width
H  = 15;    // grip length (per side)
Rf = 3;     // fillet radius
Th = 4;     // thickness

// upper boundary (y > 0)
Point(1)  = {0,  Wg/2, 0};
Point(2)  = {H,  Wg/2, 0};
Point(3)  = {H,  Wt/2 + Rf, 0};        // shoulder -> fillet tangent
Point(4)  = {H + Rf, Wt/2, 0};         // fillet -> gauge tangent
Point(5)  = {Lg - H - Rf, Wt/2, 0};
Point(6)  = {Lg - H, Wt/2 + Rf, 0};
Point(7)  = {Lg - H, Wg/2, 0};
Point(8)  = {Lg, Wg/2, 0};
// lower boundary (y < 0)
Point(9)  = {0, -Wg/2, 0};
Point(10) = {H, -Wg/2, 0};
Point(11) = {H, -Wt/2 - Rf, 0};
Point(12) = {H + Rf, -Wt/2, 0};
Point(13) = {Lg - H - Rf, -Wt/2, 0};
Point(14) = {Lg - H, -Wt/2 - Rf, 0};
Point(15) = {Lg - H, -Wg/2, 0};
Point(16) = {Lg, -Wg/2, 0};
// fillet arc centers
pc1 = newp; Point(pc1) = {H + Rf, Wt/2 + Rf, 0};
pc2 = newp; Point(pc2) = {Lg - H - Rf, Wt/2 + Rf, 0};
pc3 = newp; Point(pc3) = {H + Rf, -Wt/2 - Rf, 0};
pc4 = newp; Point(pc4) = {Lg - H - Rf, -Wt/2 - Rf, 0};

Line(1)  = {1, 2};
Line(2)  = {2, 3};
Circle(3) = {3, pc1, 4};
Line(4)  = {4, 5};
Circle(5) = {5, pc2, 6};
Line(6)  = {6, 7};
Line(7)  = {7, 8};
Line(8)  = {1, 9};
Line(9)  = {9, 10};
Line(10) = {10, 11};
Circle(11) = {12, pc3, 11};
Line(12) = {12, 13};
Circle(13) = {14, pc4, 13};
Line(14) = {14, 15};
Line(15) = {15, 16};
Line(16) = {16, 8};
Line(17) = {8, 16};   // right edge

Curve Loop(1) = {1, 2, 3, 4, 5, 6, 7, 17, -15, -14, 13, -12, 11, -10, -9, -8};
Plane Surface(1) = {1};

Extrude {0, 0, Th} { Surface{1}; Layers{4}; }
Translate {0, 0, -Th/2} { Volume{1}; }

// mesh sizes: fine in the gauge, coarser in the grips
Field[1] = Box;
Field[1].VIn  = 1.2;
Field[1].VOut = 3.0;
Field[1].XMin = H;   Field[1].XMax = Lg - H;
Field[1].YMin = -Wt/2 - 1; Field[1].YMax = Wt/2 + 1;
Field[1].ZMin = -Th; Field[1].ZMax = Th;
Field[1].Thickness = 4;
Background Field = 1;

Mesh.ElementOrder = 2;
Mesh.SecondOrderIncomplete = 0;
Mesh.Algorithm3D = 1;   // Delaunay

Physical Volume("dogbone") = {1};
