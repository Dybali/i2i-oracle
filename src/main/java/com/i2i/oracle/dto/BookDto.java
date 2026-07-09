package com.i2i.oracle.dto;

public record BookDto(
        Long id,
        String title,
        String authorName,
        String publisherName
) {
}