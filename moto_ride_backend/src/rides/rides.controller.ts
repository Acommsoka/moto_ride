import {
  Controller,
  Post,
  Body,
  UseGuards,
  Req,
  Get,
  Param,
} from '@nestjs/common';
import type { CreateRideDto } from './rides.service';
import { RidesService } from './rides.service';
import { AuthGuard } from '@nestjs/passport';
import { RolesGuard } from '../auth/roles.guard';
import { Roles } from '../auth/roles.decorator';

@Controller('rides')
export class RidesController {
  constructor(private readonly ridesService: RidesService) { }

  @UseGuards(AuthGuard('jwt'), RolesGuard)
  @Roles('client')
  @Post()
  create(
    @Body() body: CreateRideDto,
    @Req() req: { user: { userId: string } },
  ) {
    const clientId = req.user.userId;
    return this.ridesService.create(clientId, body);
  }

  @UseGuards(AuthGuard('jwt'), RolesGuard)
  @Roles('client')
  @Get('client')
  getClientRides(@Req() req: { user: { userId: string } }) {
    const clientId = req.user.userId;
    return this.ridesService.findClientRides(clientId);
  }

  @UseGuards(AuthGuard('jwt'), RolesGuard)
  @Roles('client')
  @Get('client/active')
  getClientActiveRide(@Req() req: { user: { userId: string } }) {
    const clientId = req.user.userId;
    return this.ridesService.findClientActiveRide(clientId);
  }

  @UseGuards(AuthGuard('jwt'), RolesGuard)
  @Roles('driver')
  @Get('open')
  getOpenRides() {
    return this.ridesService.findOpenRides();
  }

  @UseGuards(AuthGuard('jwt'), RolesGuard)
  @Roles('driver')
  @Get('driver/active')
  getDriverActiveRide(@Req() req: { user: { userId: string } }) {
    const driverUserId = req.user.userId;
    return this.ridesService.findDriverActiveRide(driverUserId);
  }

  @UseGuards(AuthGuard('jwt'), RolesGuard)
  @Roles('driver')
  @Post(':id/accept')
  acceptRide(
    @Param('id') id: string,
    @Req() req: { user: { userId: string } },
  ) {
    const driverUserId = req.user.userId;
    return this.ridesService.acceptRide(id, driverUserId);
  }

  @UseGuards(AuthGuard('jwt'), RolesGuard)
  @Roles('driver')
  @Post(':id/start')
  startRide(
    @Param('id') id: string,
    @Req() req: { user: { userId: string } },
  ) {
    const driverUserId = req.user.userId;
    return this.ridesService.startRide(id, driverUserId);
  }

  @UseGuards(AuthGuard('jwt'), RolesGuard)
  @Roles('driver')
  @Post(':id/complete')
  completeRide(
    @Param('id') id: string,
    @Req() req: { user: { userId: string } },
  ) {
    const driverUserId = req.user.userId;
    return this.ridesService.completeRide(id, driverUserId);
  }
}
