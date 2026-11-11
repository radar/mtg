# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe Magic::CardParser::Rules::SelfTypeGrant do
  include CardParserHelpers
  include_context "two player game"

  def card(text)
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
  end

  before { go_to_main_phase! }

  context "\"~ is the chosen type in addition to its other types.\" (Adaptive Automaton)" do
    before do
      card("Parsed Chosen Automaton {3}\nArtifact Creature — Construct\nAs ~ enters, choose a creature type.\n" \
           "~ is the chosen type in addition to its other types.\nOther creatures you control of the chosen type get +1/+1.\n2/2\n")
    end

    it "becomes the chosen type as well as a Construct" do
      automaton = ResolvePermanent("Parsed Chosen Automaton", owner: p1)
      expect(automaton.type?("Elf")).to be(false)

      game.resolve_choice!(creature_type: "Elf")
      game.tick!

      expect(automaton.type?("Elf")).to be(true)
      expect(automaton.type?("Construct")).to be(true)
    end

    it "gets bigger from a second one naming the same type" do
      first = ResolvePermanent("Parsed Chosen Automaton", owner: p1)
      game.resolve_choice!(creature_type: "Elf")
      ResolvePermanent("Parsed Chosen Automaton", owner: p1)
      game.resolve_choice!(creature_type: "Elf")
      game.tick!

      expect(first.power).to eq(3)
    end
  end

  context "\"As long as ~ has three or more +1/+1 counters on it, it has flying and is a Knight ...\" (Skyknight Squire)" do
    before do
      card("Parsed Squire {1}{W}\nCreature — Cat Scout\nAs long as ~ has three or more +1/+1 counters on it, " \
           "it has flying and is a Knight in addition to its other types.\n1/1\n")
    end

    let!(:squire) { ResolvePermanent("Parsed Squire", owner: p1) }

    it "is neither a Knight nor flying with two counters" do
      2.times { squire.add_counter(Magic::Counters::Plus1Plus1) }
      game.tick!

      expect(squire.type?("Knight")).to be(false)
      expect(squire).not_to have_keyword(Magic::Keywords::FLYING)
    end

    it "is a flying Knight Cat with three counters" do
      3.times { squire.add_counter(Magic::Counters::Plus1Plus1) }
      game.tick!

      expect(squire.type?("Knight")).to be(true)
      expect(squire.type?("Cat")).to be(true)
      expect(squire).to have_keyword(Magic::Keywords::FLYING)
    end
  end
end
