import { Injectable } from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { In, Repository } from 'typeorm';
import { Ride } from './entities/ride.entity';
import { User } from '../users/entities/user.entity';
import { Driver } from '../drivers/entities/driver.entity';

export type CreateRideDto = {
  pickupLocation: string;
  dropoffLocation: string;
  pickupLat?: number;
  pickupLng?: number;
  dropoffLat?: number;
  dropoffLng?: number;
};

@Injectable()
export class RidesService {
  constructor(
    @InjectRepository(Ride)
    private ridesRepository: Repository<Ride>,
    @InjectRepository(User)
    private usersRepository: Repository<User>,
    @InjectRepository(Driver)
    private driversRepository: Repository<Driver>,
  ) { }

  async create(clientId: string, dto: CreateRideDto): Promise<Ride> {
    const client = await this.usersRepository.findOne({
      where: { id: clientId },
    });
    const fare = this.calculateFare(dto);
    const ride = this.ridesRepository.create({
      client: client as User,
      driver: null,
      pickupLocation: dto.pickupLocation,
      dropoffLocation: dto.dropoffLocation,
      pickupLat: dto.pickupLat ?? null,
      pickupLng: dto.pickupLng ?? null,
      dropoffLat: dto.dropoffLat ?? null,
      dropoffLng: dto.dropoffLng ?? null,
      fare,
      status: 'requested',
    });
    return this.ridesRepository.save(ride);
  }

  async findClientRides(clientId: string): Promise<Ride[]> {
    return this.ridesRepository.find({
      where: { client: { id: clientId } },
      order: { created_at: 'DESC' },
    });
  }

  async findOpenRides(): Promise<Ride[]> {
    return this.ridesRepository.find({
      where: { status: 'requested' },
      order: { created_at: 'ASC' },
      relations: ['client'],
    });
  }

  async acceptRide(rideId: string, driverUserId: string): Promise<Ride | null> {
    const driverUser = await this.usersRepository.findOne({
      where: { id: driverUserId },
    });
    let driver = await this.driversRepository.findOne({
      where: { user: { id: driverUserId } },
      relations: ['user'],
    });
    if (!driver) {
      driver = this.driversRepository.create({
        user: driverUser as User,
      });
      driver = await this.driversRepository.save(driver);
    }
    const ride = await this.ridesRepository.findOne({
      where: { id: rideId },
      relations: ['client', 'driver'],
    });
    if (!ride) {
      return null;
    }
    ride.driver = driver;
    ride.status = 'accepted';
    return this.ridesRepository.save(ride);
  }

  async findClientActiveRide(clientId: string): Promise<Ride | null> {
    return this.ridesRepository.findOne({
      where: {
        client: { id: clientId },
        status: In(['accepted', 'in_progress']),
      },
      order: { created_at: 'DESC' },
      relations: ['client', 'driver'],
    });
  }

  async findDriverActiveRide(driverUserId: string): Promise<Ride | null> {
    const driver = await this.driversRepository.findOne({
      where: { user: { id: driverUserId } },
      relations: ['user'],
    });
    if (!driver) {
      return null;
    }
    return this.ridesRepository.findOne({
      where: {
        driver: { id: driver.id },
        status: In(['accepted', 'in_progress']),
      },
      order: { created_at: 'DESC' },
      relations: ['client', 'driver'],
    });
  }

  async startRide(rideId: string, driverUserId: string): Promise<Ride | null> {
    const ride = await this.ridesRepository.findOne({
      where: { id: rideId },
      relations: ['client', 'driver'],
    });
    if (!ride || !ride.driver) {
      return null;
    }
    const driver = await this.driversRepository.findOne({
      where: { user: { id: driverUserId } },
      relations: ['user'],
    });
    if (!driver || ride.driver.id !== driver.id) {
      return null;
    }
    ride.status = 'in_progress';
    return this.ridesRepository.save(ride);
  }

  async completeRide(
    rideId: string,
    driverUserId: string,
  ): Promise<Ride | null> {
    const ride = await this.ridesRepository.findOne({
      where: { id: rideId },
      relations: ['client', 'driver'],
    });
    if (!ride || !ride.driver) {
      return null;
    }
    const driver = await this.driversRepository.findOne({
      where: { user: { id: driverUserId } },
      relations: ['user'],
    });
    if (!driver || ride.driver.id !== driver.id) {
      return null;
    }
    ride.status = 'completed';
    if (ride.fare == null) {
      ride.fare = this.calculateFare({
        pickupLocation: ride.pickupLocation,
        dropoffLocation: ride.dropoffLocation,
        pickupLat: ride.pickupLat ?? undefined,
        pickupLng: ride.pickupLng ?? undefined,
        dropoffLat: ride.dropoffLat ?? undefined,
        dropoffLng: ride.dropoffLng ?? undefined,
      });
    }
    return this.ridesRepository.save(ride);
  }

  private calculateFare(dto: CreateRideDto): number | null {
    if (
      dto.pickupLat == null ||
      dto.pickupLng == null ||
      dto.dropoffLat == null ||
      dto.dropoffLng == null
    ) {
      return null;
    }
    const distanceKm = this.calculateDistanceKm(
      dto.pickupLat,
      dto.pickupLng,
      dto.dropoffLat,
      dto.dropoffLng,
    );
    const perKmRate = 700;
    const fare = perKmRate * distanceKm;
    return Math.round(fare * 100) / 100;
  }

  private calculateDistanceKm(
    lat1: number,
    lon1: number,
    lat2: number,
    lon2: number,
  ): number {
    const toRad = (value: number) => (value * Math.PI) / 180;
    const R = 6371;
    const dLat = toRad(lat2 - lat1);
    const dLon = toRad(lon2 - lon1);
    const a =
      Math.sin(dLat / 2) * Math.sin(dLat / 2) +
      Math.cos(toRad(lat1)) *
      Math.cos(toRad(lat2)) *
      Math.sin(dLon / 2) *
      Math.sin(dLon / 2);
    const c = 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
    return R * c;
  }
}
