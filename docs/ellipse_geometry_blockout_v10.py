
import numpy as np
import matplotlib.pyplot as plt
from matplotlib.collections import PolyCollection

# =========================================================
# Ellipse geometry blockout v10
# Trial version:
# - foci moved to 1/4 and 3/4 of the full major axis
# - this means c = a/2 and eccentricity e = 0.5
# - color order kept from v9
# =========================================================

# ---------- math helpers ----------
def normalize_vec(v):
    v = np.asarray(v, dtype=float)
    n = np.linalg.norm(v)
    return v if n == 0 else v / n

def normalize_rows(v):
    v = np.asarray(v, dtype=float)
    n = np.linalg.norm(v, axis=-1, keepdims=True)
    n = np.where(n == 0, 1.0, n)
    return v / n

def triangle_normals(verts, faces):
    p0 = verts[faces[:, 0]]
    p1 = verts[faces[:, 1]]
    p2 = verts[faces[:, 2]]
    n = np.cross(p1 - p0, p2 - p0)
    return normalize_rows(n)

def quad_faces(nu, nv, wrap_u=False, wrap_v=False):
    faces = []
    u_max = nu if wrap_u else nu - 1
    v_max = nv if wrap_v else nv - 1
    for i in range(u_max):
        i2 = (i + 1) % nu
        for j in range(v_max):
            j2 = (j + 1) % nv
            a = i * nv + j
            b = i2 * nv + j
            c = i2 * nv + j2
            d = i * nv + j2
            faces.append([a, b, c])
            faces.append([a, c, d])
    return np.asarray(faces, dtype=int)

def make_surface_grid(points):
    nu, nv, _ = points.shape
    verts = points.reshape(-1, 3)
    faces = quad_faces(nu, nv, wrap_u=True, wrap_v=False)
    return verts, faces

# ---------- geometry ----------
def ellipse_frame(a, b, t):
    center = np.stack(
        [a * np.cos(t), b * np.sin(t), np.zeros_like(t)],
        axis=-1
    )
    tangent = np.stack(
        [-a * np.sin(t), b * np.cos(t), np.zeros_like(t)],
        axis=-1
    )
    tangent = normalize_rows(tangent)

    normal_in_plane = np.stack(
        [-tangent[:, 1], tangent[:, 0], np.zeros_like(tangent[:, 0])],
        axis=-1
    )
    normal_in_plane = normalize_rows(normal_in_plane)

    z_axis = np.tile(np.array([0.0, 0.0, 1.0]), (len(t), 1))
    return center, tangent, normal_in_plane, z_axis

def mesh_elliptical_tube(a, b, radius, n_t=220, n_phi=22):
    t = np.linspace(0, 2 * np.pi, n_t, endpoint=False)
    phi = np.linspace(0, 2 * np.pi, n_phi)

    center, tangent, normal_in_plane, z_axis = ellipse_frame(a, b, t)
    T, P = np.meshgrid(np.arange(n_t), phi, indexing="ij")

    points = (
        center[T]
        + radius * np.cos(P)[..., None] * normal_in_plane[T]
        + radius * np.sin(P)[..., None] * z_axis[T]
    )
    return make_surface_grid(points)

def orthonormal_basis_from_axis(axis):
    axis = normalize_vec(axis)
    z_axis = np.array([0.0, 0.0, 1.0])

    u = np.cross(z_axis, axis)
    if np.linalg.norm(u) < 1e-8:
        u = np.array([1.0, 0.0, 0.0])
    u = normalize_vec(u)

    v = normalize_vec(np.cross(axis, u))
    return axis, u, v

def mesh_annular_disc(
    center,
    axis,
    outer_r=0.82,
    inner_r=0.26,
    thickness=0.60,
    n_theta=56,
    n_s=10,
    n_r=16,
):
    axis, u, v = orthonormal_basis_from_axis(axis)
    center = np.asarray(center, dtype=float)
    meshes = []

    theta = np.linspace(0, 2 * np.pi, n_theta, endpoint=False)
    s = np.linspace(-thickness / 2, thickness / 2, n_s)
    TH, SS = np.meshgrid(theta, s, indexing="ij")

    points = (
        center
        + SS[..., None] * axis
        + outer_r * np.cos(TH)[..., None] * u
        + outer_r * np.sin(TH)[..., None] * v
    )
    meshes.append(make_surface_grid(points))

    points = (
        center
        + SS[..., None] * axis
        + inner_r * np.cos(TH)[..., None] * u
        + inner_r * np.sin(TH)[..., None] * v
    )
    meshes.append(make_surface_grid(points))

    r = np.linspace(inner_r, outer_r, n_r)
    TH, RR = np.meshgrid(theta, r, indexing="ij")
    for sign in (-1, 1):
        points = (
            center
            + sign * thickness / 2 * axis
            + RR[..., None] * np.cos(TH)[..., None] * u
            + RR[..., None] * np.sin(TH)[..., None] * v
        )
        meshes.append(make_surface_grid(points))

    return meshes

def mesh_open_vertical_cylinder(
    center_xy,
    radius=0.34,
    zmin=-50.0,
    zmax=50.0,
    n_theta=56,
    n_z=80,
):
    cx, cy = center_xy
    theta = np.linspace(0, 2 * np.pi, n_theta, endpoint=False)
    z = np.linspace(zmin, zmax, n_z)
    TH, ZZ = np.meshgrid(theta, z, indexing="ij")

    points = np.stack(
        [
            cx + radius * np.cos(TH),
            cy + radius * np.sin(TH),
            ZZ,
        ],
        axis=-1,
    )
    return make_surface_grid(points)

# ---------- camera ----------
def make_camera(eye, target, up=(0, 0, 1), f=1.9):
    eye = np.asarray(eye, dtype=float)
    target = np.asarray(target, dtype=float)
    up = np.asarray(up, dtype=float)

    forward = normalize_vec(target - eye)
    right = normalize_vec(np.cross(forward, up))
    true_up = normalize_vec(np.cross(right, forward))

    return {
        "eye": eye,
        "forward": forward,
        "right": right,
        "up": true_up,
        "f": f,
    }

def project_points(points, camera):
    relative = points - camera["eye"]
    x = relative @ camera["right"]
    y = relative @ camera["up"]
    z = relative @ camera["forward"]
    projected_x = camera["f"] * x / z
    projected_y = camera["f"] * y / z
    return np.stack([projected_x, projected_y, z], axis=-1)

def shade_colors(
    base_rgb,
    normals,
    light_dir=np.array([-0.40, -0.30, 0.86]),
    ambient=0.58,
    diffuse=0.42,
):
    light_dir = normalize_vec(light_dir)
    n_dot_l = np.clip(normals @ light_dir, 0.0, 1.0)
    intensity = ambient + diffuse * n_dot_l
    return np.clip(base_rgb[None, :] * intensity[:, None], 0, 1)

# ---------- software renderer ----------
all_items = []
framing_points = []

def add_mesh_global(
    vertices,
    faces,
    base_color,
    alpha,
    camera,
    include_in_framing=True,
):
    projected = project_points(vertices, camera)
    triangles = projected[faces]

    visible = np.all(triangles[..., 2] > 0.05, axis=1)
    if not np.any(visible):
        return

    triangles = triangles[visible]
    world_faces = faces[visible]

    normals = triangle_normals(vertices, world_faces)
    colors = shade_colors(np.asarray(base_color, dtype=float), normals)
    depths = triangles[..., 2].mean(axis=1)

    for triangle, color, depth in zip(triangles[..., :2], colors, depths):
        all_items.append((depth, triangle, np.r_[color, alpha]))

    if include_in_framing:
        framing_points.append(triangles[..., :2].reshape(-1, 2))

# ---------- scene ----------
a = 6.0
c = 3.0                      # 1/4 and 3/4 along full major axis
b = np.sqrt(a * a - c * c)   # sqrt(27)
e = c / a                    # 0.5

disc_outer_r = 0.82
disc_inner_r = 0.26
disc_thickness = 0.60
rod_radius = 0.08
water_radius = disc_outer_r * 0.85

paper_color = np.array([0.96, 0.94, 0.89])

camera = make_camera(
    eye=np.array([8.3, -7.2, 5.4]),
    target=np.array([0.0, 0.0, 0.0]),
    up=np.array([0.0, 0.0, 1.0]),
    f=1.9,
)

disc_names = [
    "Нейтральный серый пустошей",
    "Инфракрасный тёплый серый",
    "Серо-красный фронтир",
    "Красный",
    "Красно-оранжевый",
    "Золотой",
    "Жёлтый",
    "Жёлто-зелёный",
    "Зелёный",
    "Бирюзовый",
    "Голубой",
    "Синий",
    "Сине-фиолетовый",
    "Фиолетовый",
    "Ультрафиолетовый серый",
    "Холодный серый",
]

disc_colors = [
    (0.45, 0.44, 0.43),
    (0.48, 0.43, 0.41),
    (0.57, 0.44, 0.42),
    (0.78, 0.39, 0.38),
    (0.82, 0.49, 0.35),
    (0.78, 0.64, 0.29),
    (0.83, 0.79, 0.37),
    (0.69, 0.77, 0.42),
    (0.44, 0.63, 0.44),
    (0.37, 0.66, 0.63),
    (0.40, 0.72, 0.85),
    (0.37, 0.51, 0.72),
    (0.43, 0.43, 0.70),
    (0.54, 0.42, 0.69),
    (0.48, 0.50, 0.55),
    (0.43, 0.45, 0.48),
]

# Water
vertices, faces = mesh_elliptical_tube(a, b, water_radius, n_t=260, n_phi=24)
add_mesh_global(vertices, faces, base_color=(0.34, 0.68, 0.96), alpha=0.28, camera=camera)

# Central rod
vertices, faces = mesh_elliptical_tube(a, b, rod_radius, n_t=260, n_phi=18)
add_mesh_global(vertices, faces, base_color=(0.50, 0.53, 0.57), alpha=1.0, camera=camera)

# Sixteen discs
disc_angles = np.linspace(0, 2 * np.pi, 16, endpoint=False)
for index, angle in enumerate(disc_angles):
    center = np.array([a * np.cos(angle), b * np.sin(angle), 0.0])
    axis = np.array([-a * np.sin(angle), b * np.cos(angle), 0.0])

    outer_side, inner_side, cap_a, cap_b = mesh_annular_disc(
        center, axis, outer_r=disc_outer_r, inner_r=disc_inner_r, thickness=disc_thickness
    )

    add_mesh_global(*outer_side, base_color=disc_colors[index], alpha=1.0, camera=camera)
    add_mesh_global(*inner_side, base_color=(0.42, 0.44, 0.46), alpha=1.0, camera=camera)
    add_mesh_global(*cap_a, base_color=(0.75, 0.77, 0.79), alpha=1.0, camera=camera)
    add_mesh_global(*cap_b, base_color=(0.75, 0.77, 0.79), alpha=1.0, camera=camera)

# Stream at first focus
stream_vertices, stream_faces = mesh_open_vertical_cylinder(
    center_xy=(-c, 0.0), radius=0.34, zmin=-50.0, zmax=50.0
)
add_mesh_global(
    stream_vertices,
    stream_faces,
    base_color=(0.91, 0.72, 0.16),
    alpha=1.0,
    camera=camera,
    include_in_framing=False,
)

# Draw
sorted_items = sorted(all_items, key=lambda item: -item[0])
polygons = [item[1] for item in sorted_items]
rgba_colors = np.array([item[2] for item in sorted_items])

fig, ax = plt.subplots(figsize=(8, 8), dpi=180)
fig.patch.set_facecolor(paper_color)
ax.set_facecolor(paper_color)

collection = PolyCollection(
    polygons,
    facecolors=rgba_colors,
    edgecolors="none",
    linewidths=0.0,
    closed=True,
)
ax.add_collection(collection)

# Debris swarm at second focus
rng = np.random.default_rng(15)
debris_xyz = np.column_stack(
    [
        rng.normal(c, 0.28, 90),
        rng.normal(0.0, 0.28, 90),
        rng.normal(0.0, 0.30, 90),
    ]
)
debris_projected = project_points(debris_xyz, camera)
visible_debris = debris_projected[:, 2] > 0.05
debris_projected = debris_projected[visible_debris]

debris_sizes = np.clip(10 * (1.3 / debris_projected[:, 2]) + 3, 5, 12)
ax.scatter(
    debris_projected[:, 0],
    debris_projected[:, 1],
    s=debris_sizes,
    c=[(0.34, 0.35, 0.37, 0.95)],
    edgecolors="none",
    zorder=10,
)

# Framing based only on Ellipse geometry, not on Stream height
frame_xy = np.concatenate(framing_points, axis=0)
x_min, y_min = frame_xy.min(axis=0)
x_max, y_max = frame_xy.max(axis=0)
x_padding = (x_max - x_min) * 0.08
y_padding = (y_max - y_min) * 0.08

ax.set_xlim(x_min - x_padding, x_max + x_padding)
ax.set_ylim(y_min - y_padding, y_max + y_padding)
ax.set_aspect("equal")
ax.axis("off")

output_path = "/mnt/data/ellipse_geometry_blockout_v10.png"
plt.savefig(output_path, bbox_inches="tight", pad_inches=0.02, facecolor=fig.get_facecolor())
plt.close(fig)

print("Trial parameters:")
print(f"a = {a}")
print(f"b = {b}")
print(f"c = {c}")
print(f"e = {e}")
print(f"Focus 1 = ({-c}, 0, 0)")
print(f"Focus 2 = ({c}, 0, 0)")
print(output_path)
