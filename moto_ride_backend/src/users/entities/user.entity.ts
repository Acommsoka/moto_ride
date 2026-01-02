import {
  Entity,
  PrimaryGeneratedColumn,
  Column,
  CreateDateColumn,
} from 'typeorm';

@Entity('users')
export class User {
  @PrimaryGeneratedColumn('uuid')
  id: string;

  @Column({ unique: true })
  email: string;

  @Column()
  password: string; // hashed

  @Column({ nullable: true })
  name: string;

  @Column({ unique: true, nullable: true })
  phone: string;

  @Column({
    type: 'enum',
    enum: ['admin', 'driver', 'client', 'government'],
    default: 'client',
  })
  role: 'admin' | 'driver' | 'client' | 'government';

  @Column({ default: 'active' })
  status: string;

  @CreateDateColumn()
  created_at: Date;
}
