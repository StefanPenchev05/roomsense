# RoomSense Desktop — Development Guidelines

## 1. Project Overview

RoomSense is an IoT-based environmental monitoring and management platform that collects environmental measurements from IoT devices connected to a central Raspberry Pi server.

The desktop application provides a centralised environment for environmental monitoring, historical analytics, room management, IoT device management, alerts and infrastructure monitoring.

## 2. Technology Requirements

- Programming language: Dart.
- Application framework: Flutter.
- Target platforms: Windows, macOS and Linux.

The application should be maintainable, scalable and extensible.

## 3. Application Architecture

The application must follow **Feature-First Architecture with internal architectural layers**.

Each feature should maintain a clear separation between the following responsibilities, where appropriate:

- Domain.
- Application.
- Infrastructure.
- Presentation.

Maintain clear feature boundaries, separation of concerns and well-defined dependencies between architectural layers.

Avoid unnecessary abstractions, excessive boilerplate and premature complexity.

The exact folder structure, design patterns, state management approach, libraries and implementation details remain open to independent technical decisions.

## 4. Design Requirements

Use the `apple-design` skill throughout the design and implementation of the RoomSense desktop application.

Before implementing or modifying the interface, read and follow the instructions provided by the skill.

The application should deliver a polished, intuitive and professional desktop experience that reflects Apple's design principles, while remaining suitable for a technical IoT environmental monitoring platform.

Maintain visual consistency across all application sections, including components, typography, spacing, navigation, visual hierarchy, interactions and accessibility.

Preserve compatibility with Windows, macOS and Linux.

You have creative freedom regarding the specific visual design, component layouts, data visualisations and interaction patterns, provided they respect the design principles established by the `apple-design` skill.

Apply these design requirements to all current and future RoomSense application sections.

## 5. Current Development Phase

The application is currently being developed as an interactive desktop prototype.

All environmental measurements, IoT devices, users and server communication should be simulated.

The application should not require real IoT hardware, backend services or database connections during this phase.

Simulated data should be consistent across application features and structured to support future backend integration.

## 6. Development Workflow

Develop individual application features in dedicated Git feature branches.

Preserve existing functionality and architectural decisions when implementing new features.

Implement only the functionality requested in the current development task.

Do not prematurely implement unrelated application sections.

Verify that the application builds successfully and that existing functionality continues to operate after making changes.

## 7. General Development Principles

- Maintain consistent code quality throughout the project.
- Preserve the established visual identity.
- Reuse existing components where appropriate.
- Maintain consistency between related application features.
- Keep business logic independent of Flutter-specific functionality where appropriate.
- Ensure future integration with the RoomSense backend remains possible.
- Make independent technical and design decisions within the established project requirements.