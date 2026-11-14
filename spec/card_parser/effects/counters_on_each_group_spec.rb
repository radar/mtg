# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

# "Put N <kind> counter(s) on each <group>": the group is any permanent description PermanentTarget
# reads as a target ("tapped creature you control", "artifact creature you control", "attacking creature",
# "creature you control with flying", "red planeswalker you control"), "... with a +1/+1 counter on it",
# "creature your opponents control" and "creature target player controls".
RSpec.describe "Put counters on each <group>" do
  include CardParserHelpers
  include_context "two player game"

  def plus(permanent) = permanent.counters.of_type(Magic::Counters::Plus1Plus1).count
  def minus(permanent) = permanent.counters.of_type(Magic::Counters::Minus1Minus1).count

  it "reads groups the target grammar knows" do
    effect = Magic::CardParser::Effect
    expect(effect.parse("Put a -1/-1 counter on each attacking creature.").resolve_call).to include("battlefield.creatures.attacking.each")
    expect(effect.parse("Put a +1/+1 counter on each creature you control with flying.").resolve_call).to include("has_keyword?(Keywords::FLYING)")
    expect(effect.parse("Put a loyalty counter on each red planeswalker you control.").resolve_call)
      .to include("battlefield.controlled_by(controller).planeswalkers.select { _1.colors.include?(:red) }.each")
    expect(effect.parse("Put a +1/+1 counter on each creature your opponents control.").resolve_call)
      .to include("battlefield.not_controlled_by(controller).creatures.each")
    expect(effect.parse("Put a +1/+1 counter on each legendary creature you control.").resolve_call).to include(".select(&:legendary?)")
  end

  it "leaves +1/+1 counters on a non-creature group unparsed" do
    expect(Magic::CardParser::Effect.parse("Put a +1/+1 counter on each land you control.")).to be_nil
  end

  context "with Steel Overseer ({T}: each artifact creature you control)" do
    let(:text) { "Steel Overseer {2}\nArtifact Creature — Construct\n{T}: Put a +1/+1 counter on each artifact creature you control.\n1/1\n" }

    it "counters only your artifact creatures" do
      expect(Magic::CardParser::Coverage.check(text)).to be_supported
      load_card(text)
      overseer = ResolvePermanent("Steel Overseer", owner: p1)
      bear = ResolvePermanent("Grizzly Bears", owner: p1)
      theirs = ResolvePermanent("Steel Overseer", owner: p2)

      p1.activate_ability(ability: overseer.activated_abilities.first)
      game.stack.resolve!

      expect(plus(overseer)).to eq(1)
      expect(plus(bear)).to eq(0)
      expect(plus(theirs)).to eq(0)
    end
  end

  context "with Dueling Coach (each creature you control with a +1/+1 counter on it)" do
    let(:text) { "Dueling Coach {2}{W}\nCreature — Human Monk\n{4}{W}, {T}: Put a +1/+1 counter on each creature you control with a +1/+1 counter on it.\n3/3\n" }

    it "counters only creatures that already have one" do
      expect(Magic::CardParser::Coverage.check(text)).to be_supported
      load_card(text)
      coach = ResolvePermanent("Dueling Coach", owner: p1)
      countered = ResolvePermanent("Grizzly Bears", owner: p1)
      countered.add_counter(Magic::Counters::Plus1Plus1)
      plain = ResolvePermanent("Savannah Lions", owner: p1)

      p1.add_mana(white: 5)
      p1.activate_ability(ability: coach.activated_abilities.first) { _1.pay_mana(generic: { white: 4 }, white: 1) }
      game.stack.resolve!

      expect(plus(countered)).to eq(2)
      expect(plus(plain)).to eq(0)
      expect(plus(coach)).to eq(0)
    end
  end

  context "with Contagion Engine (each creature target player controls)" do
    let(:text) { "Parsed Contagion Engine {6}\nArtifact\nWhen ~ enters, put a -1/-1 counter on each creature target player controls.\n" }

    it "counters every creature the chosen player controls" do
      expect(Magic::CardParser::Coverage.check(text)).to be_supported
      load_card(text)
      mine = ResolvePermanent("Grizzly Bears", owner: p1)
      theirs = ResolvePermanent("Grizzly Bears", owner: p2)

      ResolvePermanent("Parsed Contagion Engine", owner: p1)
      game.resolve_choice!(target: p2)
      game.stack.resolve!
      game.settle!

      expect(minus(theirs)).to eq(1)
      expect(minus(mine)).to eq(0)
    end
  end

  context "with Choking Fumes (each attacking creature)" do
    let(:text) { "Choking Fumes {2}{W}\nInstant\nPut a -1/-1 counter on each attacking creature.\n" }

    it "counters attackers only" do
      expect(Magic::CardParser::Coverage.check(text)).to be_supported
      load_card(text)
      attacker = ResolvePermanent("Grizzly Bears", owner: p1)
      home = ResolvePermanent("Savannah Lions", owner: p1)
      skip_to_combat!
      current_turn.declare_attackers!
      p1.declare_attacker(attacker:, target: p2)
      current_turn.attackers_declared!
      game.settle!

      cast_and_resolve(card: Card("Choking Fumes", owner: p2), player: p2)

      expect(minus(attacker)).to eq(1)
      expect(minus(home)).to eq(0)
    end
  end

  context "with a flying counter on each tapped creature (Night of the Flying Merfolk, chapter II)" do
    let(:text) { "Parsed Flying Lesson {2}{U}\nSorcery\nPut a flying counter on each tapped creature you control.\n" }

    it "gives your tapped creatures flying through the counter" do
      expect(Magic::CardParser::Coverage.check(text)).to be_supported
      load_card(text)
      go_to_main_phase!
      tapped = ResolvePermanent("Grizzly Bears", owner: p1).tap(&:tap!)
      untapped = ResolvePermanent("Savannah Lions", owner: p1)

      cast_and_resolve(card: Card("Parsed Flying Lesson", owner: p1), player: p1)

      expect(tapped.flying?).to be(true)
      expect(untapped.flying?).to be(false)
    end
  end
end
