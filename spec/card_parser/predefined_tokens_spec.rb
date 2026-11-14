# frozen_string_literal: true

require "spec_helper"
require_relative "card_parser_helpers"

# Real cards' text (renamed "Parsed ...") creating the engine's predefined tokens (Magic::Tokens).
RSpec.describe "CardParser predefined tokens in play" do
  include CardParserHelpers
  include_context "two player game"

  def tokens(name) = p1.permanents.by_name(name)

  def cast_spell(name, **mana)
    go_to_main_phase!
    spell = Card(name, owner: p1)
    p1.hand.add(spell)
    p1.add_mana(**mana)
    p1.cast(card: spell) { _1.auto_pay_mana }
    game.stack.resolve!
    game.settle!
  end

  context "Powerstone" do
    it "Koilos Roc: creates a tapped Powerstone when it enters" do
      load_card("Parsed Roc {4}{U}\nCreature — Bird\nFlash\nFlying\n" \
                "When this creature enters, create a tapped Powerstone token.\n3/3\n")
      ResolvePermanent("Parsed Roc", owner: p1)

      expect(tokens("Powerstone").size).to eq(1)
      powerstone = tokens("Powerstone").first
      expect(powerstone).to be_tapped
      expect(powerstone.activated_abilities.map(&:class)).to eq([Magic::Tokens::Powerstone::ManaAbility])
    end

    it "a spell that creates two tapped Powerstones (Splitting the Powerstone's line)" do
      load_card("Parsed Split {2}{U}\nInstant\nCreate two tapped Powerstone tokens.\n")
      cast_spell("Parsed Split", blue: 3)

      expect(tokens("Powerstone").size).to eq(2)
      expect(tokens("Powerstone")).to all(be_tapped)
    end
  end

  context "Blood" do
    it "Gluttonous Guest: creates a Blood on entering and gains 1 life when a Blood token is sacrificed" do
      load_card("Parsed Guest {2}{B}\nCreature — Vampire\nWhen this creature enters, create a Blood token.\n" \
                "Whenever you sacrifice a Blood token, you gain 1 life.\n1/4\n")
      ResolvePermanent("Parsed Guest", owner: p1)
      blood = tokens("Blood").first
      discarded = Card("Island", owner: p1)
      p1.hand.add(discarded)
      p1.add_mana(black: 1)

      p1.activate_ability(ability: blood.activated_abilities.first) do
        _1.pay_mana(generic: { black: 1 }).pay_discard(discarded)
      end
      game.settle!
      game.stack.resolve! until game.stack.empty?

      expect(tokens("Blood")).to be_empty
      expect(p1.life).to eq(21)
      expect(p1.hand.count).to eq(8)
    end

    it "Blood Petal Celebrant: creates a Blood when it dies" do
      load_card("Parsed Celebrant {1}{R}\nCreature — Vampire\nWhen this creature dies, create a Blood token.\n2/1\n")
      ResolvePermanent("Parsed Celebrant", owner: p1).destroy!
      game.settle!

      expect(tokens("Blood").size).to eq(1)
    end

    it "Falkenrath Celebrants: creates two Blood tokens" do
      load_card("Parsed Celebrants {4}{R}{R}\nCreature — Vampire\nMenace\nWhen this creature enters, create two Blood tokens.\n4/4\n")
      ResolvePermanent("Parsed Celebrants", owner: p1)

      expect(tokens("Blood").size).to eq(2)
    end
  end

  context "Mutagen" do
    it "Raphael, the Muscle: creates a Mutagen that grows a creature" do
      load_card("Parsed Raphael, the Muscle {2}{R}\nLegendary Creature — Mutant Ninja Turtle\n" \
                "When Parsed Raphael enters, create a Mutagen token.\n3/3\n")
      raphael = ResolvePermanent("Parsed Raphael The Muscle", owner: p1)
      go_to_main_phase!
      p1.add_mana(red: 1)
      p1.activate_ability(ability: tokens("Mutagen").first.activated_abilities.first) do
        _1.pay_mana(generic: { red: 1 }).targeting(raphael)
      end
      game.stack.resolve!

      expect(raphael.power).to eq(4)
      expect(tokens("Mutagen")).to be_empty
    end
  end

  context "Lander" do
    it "Glacier Godmaw: creates a Lander that fetches a basic land" do
      load_card("Parsed Godmaw {5}{G}{G}\nCreature — Leviathan\nTrample\nWhen this creature enters, create a Lander token.\n6/6\n")
      ResolvePermanent("Parsed Godmaw", owner: p1)
      p1.library.add(Card("Island", owner: p1))
      p1.add_mana(green: 2)
      p1.activate_ability(ability: tokens("Lander").first.activated_abilities.first) { _1.pay_mana(generic: { green: 2 }) }
      game.stack.resolve!
      game.resolve_choice!(targets: [game.choices.last.choices.first])

      expect(tokens("Lander")).to be_empty
      expect(p1.lands.size).to eq(1)
      expect(p1.lands.first).to be_tapped
    end
  end

  context "Junk" do
    it "Junk Jet: creates a Junk that exiles the top card, playable this turn" do
      load_card("Parsed Jet {1}{R}\nArtifact — Equipment\nWhen this Equipment enters, create a Junk token.\nEquip {1}\n")
      ResolvePermanent("Parsed Jet", owner: p1)
      go_to_main_phase!
      top = Card("Island", owner: p1)
      p1.library.add(top)
      p1.activate_ability(ability: tokens("Junk").first.activated_abilities.first)
      game.stack.resolve!
      p1.play_land(land: top)

      expect(tokens("Junk")).to be_empty
      expect(p1.lands.map(&:card)).to eq([top])
    end
  end

  context "Map" do
    it "Cartographer's Companion: creates a Map that makes a creature explore" do
      load_card("Parsed Companion {3}\nArtifact Creature — Gnome\nWhen this creature enters, create a Map token.\n2/1\n")
      companion = ResolvePermanent("Parsed Companion", owner: p1)
      go_to_main_phase!
      p1.library.add(Card("Grizzly Bears", owner: p1))
      p1.add_mana(blue: 1)
      p1.activate_ability(ability: tokens("Map").first.activated_abilities.first) do
        _1.pay_mana(generic: { blue: 1 }).targeting(companion)
      end
      game.stack.resolve!
      game.resolve_choice!
      game.tick!

      expect(tokens("Map")).to be_empty
      expect(companion.power).to eq(3)
      expect(p1.graveyard.cards.map(&:name)).to include("Grizzly Bears")
    end
  end

  context "Gold" do
    it "Gild: exiles a creature and creates a Gold" do
      load_card("Parsed Gild {3}{B}\nSorcery\nExile target creature. Create a Gold token.\n")
      bears = ResolvePermanent("Grizzly Bears", owner: p2)
      go_to_main_phase!
      gild = Card("Parsed Gild", owner: p1)
      p1.hand.add(gild)
      p1.add_mana(black: 4)
      p1.cast(card: gild) { _1.pay_mana(generic: { black: 3 }, black: 1).targeting(bears) }
      game.stack.resolve!

      expect(game.exile.cards).to include(bears.card)
      gold = tokens("Gold").first
      p1.activate_ability(ability: gold.activated_abilities.first) { _1.choose(:red) }
      expect(p1.mana_pool).to include(red: 1)
    end
  end

  context "Shard" do
    it "Niko, Light of Hope: creates two Shard enchantment tokens" do
      load_card("Parsed Niko, Light of Hope {2}{W}{U}\nLegendary Creature — Human Wizard\n" \
                "When Parsed Niko enters, create two Shard tokens.\n3/4\n")
      ResolvePermanent("Parsed Niko Light Of Hope", owner: p1)

      expect(tokens("Shard").size).to eq(2)
      expect(tokens("Shard")).to all(have_attributes(enchantment?: true))
    end
  end
end
