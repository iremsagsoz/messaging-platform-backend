package com.irem.messaging.user.repository;

import com.irem.messaging.user.entity.User;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

/**
 * Repository for persistence operations related to {@link User} entities.
 */
public interface UserRepository extends JpaRepository<User, UUID> {

    /**
     * Finds a user by username.
     *
     * @param username username to search for
     * @return the matching user, if present
     */
    Optional<User> findByUsername(String username);

    /**
     * Finds a user by email address.
     *
     * @param email email address to search for
     * @return the matching user, if present
     */
    Optional<User> findByEmail(String email);

    /**
     * Checks whether a user exists with the given username.
     *
     * @param username username to check
     * @return true if a matching user exists
     */
    boolean existsByUsername(String username);

    /**
     * Checks whether a user exists with the given email address.
     *
     * @param email email address to check
     * @return true if a matching user exists
     */
    boolean existsByEmail(String email);
}