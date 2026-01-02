import {
  Entity,
  PrimaryGeneratedColumn,
  Column,
  ManyToOne,
  CreateDateColumn,
  UpdateDateColumn,
} from 'typeorm';
import { User } from '../../users/entities/user.entity';
import { Driver } from '../../drivers/entities/driver.entity';

@Entity('rides')
export class Ride {
  @PrimaryGeneratedColumn('uuid')
  id: string;

  @ManyToOne(() => User, { nullable: false })
  client: User;

  @ManyToOne(() => Driver, { nullable: true })
  driver: Driver | null;

  @Column()
  pickupLocation: string;

  @Column()
  dropoffLocation: string;

  @Column({ type: 'decimal', precision: 10, scale: 6, nullable: true })
  pickupLat: number | null;

  @Column({ type: 'decimal', precision: 10, scale: 6, nullable: true })
  pickupLng: number | null;

  @Column({ type: 'decimal', precision: 10, scale: 6, nullable: true })
  dropoffLat: number | null;

  @Column({ type: 'decimal', precision: 10, scale: 6, nullable: true })
  dropoffLng: number | null;

  @Column({ type: 'decimal', precision: 10, scale: 2, nullable: true })
  fare: number | null;

  @Column({
    type: 'enum',
    enum: ['requested', 'accepted', 'in_progress', 'completed', 'cancelled'],
    default: 'requested',
  })
  status: 'requested' | 'accepted' | 'in_progress' | 'completed' | 'cancelled';

  @CreateDateColumn()
  created_at: Date;

  @UpdateDateColumn()
  updated_at: Date;
}
