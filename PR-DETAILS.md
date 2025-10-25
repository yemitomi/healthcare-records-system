## Summary

This PR introduces the records vault smart contract that enables patient-controlled medical records with secure provider access management. The contract provides encrypted data storage, granular access permissions, comprehensive audit trails, and emergency access protocols while maintaining HIPAA compliance.

## Changes

### Records Vault Contract

The contract implements comprehensive medical records management:

**Medical Record Management**
- Create encrypted medical records with versioning support
- Update existing records with automatic timestamp tracking
- Deactivate records when no longer needed
- Store encrypted data hashes with patient ownership
- Track record type and encryption version for data integrity

**Provider Access Control**
- Register healthcare providers with license verification
- Grant time-bound access to specific records
- Revoke access instantly when needed
- Multi-level access permissions (none, read, write, emergency)
- Validate provider registration before granting access

**Audit Trail System**
- Log all record access attempts with timestamps
- Track accessor identity and access type
- Record access level and emergency status
- Maintain non-repudiable audit logs
- Support compliance reporting requirements

**Emergency Access Protocol**
- Break-glass emergency access for critical care
- Dedicated emergency access logging
- Provider verification for emergency access
- Post-emergency notification system
- Separate tracking of emergency vs. normal access

**Patient Record Organization**
- Index system for patient records
- Record count tracking per patient
- Efficient record lookup by patient and index
- Support for multiple records per patient

**Emergency Contact Management**
- Designate emergency contacts with relationship tracking
- Add and remove emergency contacts
- Track emergency contact activation status

## Technical Details

- **Contract Lines**: 399 lines of Clarity code
- **Error Handling**: 9 distinct error codes for comprehensive validation
- **Data Variables**: 3 configurable parameters
- **Data Maps**: 8 maps for complete state management
- **Public Functions**: 11 functions covering all core operations
- **Read-Only Functions**: 8 query functions for data access
- **Private Functions**: 2 helper functions for logging and record management

## Key Features

**Access Management**
- Time-bound access grants with expiration
- Granular permission levels
- Instant revocation capability
- Provider registration validation

**Security**
- Encrypted data hash storage
- Patient-only record control
- Provider verification requirements
- Comprehensive audit trails

**HIPAA Compliance**
- Access control and authentication
- Audit logging of all access events
- Data integrity verification
- Emergency access protocols
- Patient consent management

## Testing

Contract passes `clarinet check` with clean compilation. All syntax is valid and ready for unit test implementation.

## Security Considerations

- All medical data stored as encrypted hashes
- Patient maintains ultimate control over records
- Provider registration required for access
- Time-bound access prevents indefinite permissions
- Emergency access fully audited and logged
- Patient-only functions ensure data sovereignty
- Access validation on every record retrieval

## Future Enhancements

This contract establishes the foundation for:
- Prescription management and tracking
- Integration with external EHR systems
- Multi-signature requirements for sensitive operations
- Automated access expiration notifications
- Patient consent management for research
- Insurance claim automation
- Cross-institutional data sharing protocols
