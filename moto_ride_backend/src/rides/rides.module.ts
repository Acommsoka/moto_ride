import { Module } from '@nestjs/common';
import { TypeOrmModule } from '@nestjs/typeorm';
import { Ride } from './entities/ride.entity';
import { User } from '../users/entities/user.entity';
import { Driver } from '../drivers/entities/driver.entity';
import { RidesService } from './rides.service';
import { RidesController } from './rides.controller';

@Module({
  imports: [TypeOrmModule.forFeature([Ride, User, Driver])],
  providers: [RidesService],
  controllers: [RidesController],
})
export class RidesModule {}
