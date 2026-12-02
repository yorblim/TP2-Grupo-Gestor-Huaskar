// Cuentas de DEMOSTRACIÓN (una por rol) para probar el sistema.
// Las contraseñas son públicas (están en el repositorio): úsalas solo para pruebas y
// elimínalas o cámbialas desde el módulo Usuarios antes de usar el sistema con datos reales.
//
// Uso:  DEMO_USERS=1 node prisma/seed-demo-users.cjs
// No modifica ni reemplaza usuarios que ya existan.
require('dotenv/config');
const { PrismaClient } = require('@prisma/client');
const bcrypt = require('bcrypt');

if (process.env.DEMO_USERS !== '1') {
  console.error('Define DEMO_USERS=1 para confirmar que quieres crear cuentas de demostración con contraseñas públicas.');
  process.exit(1);
}

const prisma = new PrismaClient();
const DEMO_USERS = [
  { name: 'Administrador Demo', email: 'admin@huaskar.com', password: 'Admin-Huaskar-2026', role: 'ADMIN' },
  { name: 'Cajero Demo', email: 'cajero@huaskar.com', password: 'Cajero-Huaskar-2026', role: 'CAJERO' },
  { name: 'Almacenero Demo', email: 'almacen@huaskar.com', password: 'Almacen-Huaskar-2026', role: 'ALMACEN' },
];

async function main() {
  for (const u of DEMO_USERS) {
    if (await prisma.user.findUnique({ where: { email: u.email } })) {
      console.log(`Ya existe ${u.email} (${u.role}); no se modificó.`);
      continue;
    }
    await prisma.user.create({ data: { name: u.name, email: u.email, password: await bcrypt.hash(u.password, 12), role: u.role } });
    console.log(`Creado ${u.email} (${u.role}).`);
  }
}

main()
  .catch((error) => { console.error(error.message); process.exitCode = 1; })
  .finally(() => prisma.$disconnect());
