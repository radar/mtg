# frozen_string_literal: true

require "spec_helper"
require_relative "card_parser_helpers"

# Class enchantments from their Oracle text: "{cost}: Level N" lines (Rules::ClassLevel), the abilities printed under
# each level (gated by ClassEnchantment.level_abilities) and "When this Class becomes level N" triggers.
RSpec.describe "CardParser generated Class enchantments" do
  include CardParserHelpers
  include_context "two player game"

  STORMCHASER = "Parsed Stormchaser's Talent {U}\nEnchantment — Class\n" \
                "(Gain the next level as a sorcery to add its ability.)\n" \
                "When this Class enters, create a 1/1 blue and red Otter creature token with prowess.\n" \
                "{3}{U}: Level 2\n" \
                "When this Class becomes level 2, return target instant or sorcery card from your graveyard to your hand.\n" \
                "{5}{U}: Level 3\n" \
                "Whenever you cast an instant or sorcery spell, create a 1/1 blue and red Otter creature token with prowess.\n"
  WIZARD = "Parsed Wizard Class {U}\nEnchantment — Class\n" \
           "(Gain the next level as a sorcery to add its ability.)\n" \
           "You have no maximum hand size.\n" \
           "{2}{U}: Level 2\n" \
           "When this Class becomes level 2, draw two cards.\n" \
           "{4}{U}: Level 3\n" \
           "Whenever you draw a card, put a +1/+1 counter on target creature you control.\n"
  RANGER = "Parsed Ranger Class {1}{G}\nEnchantment — Class\n" \
           "(Gain the next level as a sorcery to add its ability.)\n" \
           "When this Class enters, create a 2/2 green Wolf creature token.\n" \
           "{1}{G}: Level 2\n" \
           "Whenever you attack, put a +1/+1 counter on target attacking creature.\n" \
           "{3}{G}: Level 3\n" \
           "You may look at the top card of your library any time.\n" \
           "You may cast creature spells from the top of your library.\n"

  before { go_to_main_phase! }

  def level_up_ability(permanent) = permanent.activated_abilities.find { _1.is_a?(Magic::Cards::ClassEnchantment::LevelUp) }

  # `pool` is the mana to add, `payment` how it is spent on the next level's cost.
  def level_up(permanent, pool, payment)
    p1.add_mana(**pool)
    p1.activate_ability(ability: level_up_ability(permanent)) { |action| action.pay_mana(payment) }
    game.stack.resolve!
    game.settle!
  end

  describe "parsing" do
    it "generates a ClassEnchantment with level costs and the abilities of each level" do
      source = generate(STORMCHASER)

      expect(source).to include("class ParsedStormchasersTalent < ClassEnchantment")
      expect(source).to include('level_costs 2 => "{3}{U}", 3 => "{5}{U}"')
      expect(source).to include("level_abilities 2 => [LevelGainedTrigger], 3 => [SpellCastTrigger]")
      expect(source).to include("event.permanent == actor && event.level == 2")
    end

    it "reads every line of Ranger Class" do
      report = Magic::CardParser::Coverage.check(RANGER.sub("Parsed ", ""))

      expect(report.unsupported).to be_empty
    end

    it "rejects levels with a gap" do
      text = "Gap Class {U}\nEnchantment — Class\nYou have no maximum hand size.\n{2}{U}: Level 3\nWhen this Class becomes level 3, draw two cards.\n"

      expect { generate(text) }.to raise_error(Magic::CardParser::ParseError, /without gaps/)
    end

    it "rejects a level line on a card that isn't a Class" do
      text = "Not A Class {U}\nEnchantment\n{2}{U}: Level 2\n"

      expect { generate(text) }.to raise_error(Magic::CardParser::UnsupportedCard)
    end

    it "rejects a level section rule that can't be gated" do
      text = "Hand Class {U}\nEnchantment — Class\nWhen this Class enters, draw a card.\n{2}{U}: Level 2\nYou have no maximum hand size.\n"

      expect { generate(text) }.to raise_error(Magic::CardParser::UnsupportedCard, /can't be gated/)
    end
  end

  describe "Stormchaser's Talent" do
    let!(:talent_class) { load_card(STORMCHASER) }
    let!(:talent) { ResolvePermanent("Parsed Stormchaser's Talent", owner: p1) }

    def otters = p1.creatures.select { _1.name == "Otter" }

    it "creates an Otter when it enters, at level 1" do
      expect(talent.level).to eq(1)
      expect(otters.size).to eq(1)
    end

    it "gains level 2 as a sorcery and returns an instant or sorcery card from the graveyard" do
      spell = Card("Titanic Growth", owner: p1)
      p1.graveyard.add(spell)
      level_up(talent, { blue: 4 }, { generic: { blue: 3 }, blue: 1 })

      expect(talent.level).to eq(2)
      expect(p1.hand.cards).to include(spell)
    end

    it "can't gain a level at instant speed" do
      current_turn.end!
      p1.add_mana(blue: 4)

      expect(level_up_ability(talent).requirements_met?).to eq(false)
    end

    it "gains level 3 only from level 2, and no level after that" do
      expect(level_up_ability(talent).costs.first.cost).to eq(generic: 3, blue: 1)

      level_up(talent, { blue: 4 }, { generic: { blue: 3 }, blue: 1 })
      expect(level_up_ability(talent).costs.first.cost).to eq(generic: 5, blue: 1)

      level_up(talent, { blue: 6 }, { generic: { blue: 5 }, blue: 1 })
      expect(talent.level).to eq(3)
      expect(level_up_ability(talent).requirements_met?).to eq(false)
    end

    it "creates an Otter for each instant cast only once it is level 3" do
      p1.add_mana(green: 2)
      p1.cast(card: Card("Titanic Growth", owner: p1)) { _1.pay_mana(generic: { green: 1 }, green: 1); _1.targeting(otters.first) }
      game.stack.resolve!
      game.settle!
      expect(otters.size).to eq(1)

      2.times { talent.level_up! }
      game.settle!
      p1.add_mana(green: 2)
      p1.cast(card: Card("Titanic Growth", owner: p1)) { _1.pay_mana(generic: { green: 1 }, green: 1); _1.targeting(otters.first) }
      game.settle!

      expect(otters.size).to eq(2)
    end
  end

  describe "Wizard Class" do
    let!(:wizard_class) { load_card(WIZARD) }
    let!(:wizard) { ResolvePermanent("Parsed Wizard Class", owner: p1) }
    let!(:bears) { ResolvePermanent("Grizzly Bears", owner: p1) }

    def counters = bears.counters.of_type(Magic::Counters::Plus1Plus1).count

    it "draws two cards when it becomes level 2, and gives no counters for those draws" do
      expect { level_up(wizard, { blue: 3 }, { generic: { blue: 2 }, blue: 1 }) }.to change { p1.hand.cards.size }.by(2)
      expect(counters).to eq(0)
    end

    it "puts a +1/+1 counter on a creature for each card drawn at level 3" do
      wizard.level_up!
      game.settle!
      wizard.level_up!
      game.settle!
      p1.draw!
      game.settle!

      expect(counters).to eq(1)
    end
  end

  describe "Cleric Class" do
    let!(:cleric_class) do
      load_card("Parsed Cleric Class {W}\nEnchantment — Class\n" \
                "(Gain the next level as a sorcery to add its ability.)\n" \
                "If you would gain life, you gain that much life plus 1 instead.\n" \
                "{3}{W}: Level 2\n" \
                "Whenever you gain life, put a +1/+1 counter on target creature you control.\n" \
                "{4}{W}: Level 3\n" \
                "When this Class becomes level 3, return target creature card from your graveyard to the battlefield. " \
                "You gain life equal to that creature's toughness.\n")
    end
    let!(:cleric) { ResolvePermanent("Parsed Cleric Class", owner: p1) }

    def plus_ones(permanent) = permanent.counters.of_type(Magic::Counters::Plus1Plus1).count

    it "adds 1 to life gained, without counters at level 1" do
      bears = ResolvePermanent("Grizzly Bears", owner: p1)

      gain = Magic::Effects::GainLife.new(source: p1, target: p1, life: 2)
      expect { game.add_effect(gain); game.settle! }.to change { p1.life }.by(3)
      expect(plus_ones(bears)).to eq(0)
    end

    it "returns a creature card at level 3 and gains life equal to its toughness, which the level 2 trigger hears" do
      bears = Card("Grizzly Bears", owner: p1)
      p1.graveyard.add(bears)
      level_up(cleric, { white: 4 }, { generic: { white: 3 }, white: 1 })

      expect { level_up(cleric, { white: 5 }, { generic: { white: 4 }, white: 1 }) }.to change { p1.life }.by(3)
      returned = p1.creatures.find { _1.card == bears }
      expect(returned).not_to be_nil
      expect(plus_ones(returned)).to eq(1)
    end
  end

  describe "an activated ability under a level" do
    let!(:test_class) { load_card("Parsed Scholar Class {U}\nEnchantment — Class\nWhen this Class enters, draw a card.\n{1}{U}: Level 2\n{2}: Draw a card.\n") }
    let!(:scholar) { ResolvePermanent("Parsed Scholar Class", owner: p1) }

    def draw_abilities = scholar.activated_abilities.reject { _1.is_a?(Magic::Cards::ClassEnchantment::LevelUp) }

    it "can be activated only once the Class is level 2" do
      expect(draw_abilities).to be_empty

      level_up(scholar, { blue: 2 }, { generic: { blue: 1 }, blue: 1 })
      p1.add_mana(blue: 2)

      expect { p1.activate_ability(ability: draw_abilities.first) { _1.pay_mana(generic: { blue: 2 }) }; game.stack.resolve! }
        .to change { p1.hand.cards.size }.by(1)
    end
  end

  describe "Ranger Class" do
    let!(:ranger_class) { load_card(RANGER) }
    let!(:ranger) { ResolvePermanent("Parsed Ranger Class", owner: p1) }

    def wolf = p1.creatures.find { _1.name == "Wolf" }

    def casts_from_top?
      top = p1.library.first
      game.battlefield.static_abilities.any? { _1.respond_to?(:permits_casting_from_top?) && _1.permits_casting_from_top?(top) }
    end

    before { p1.library.add(Card("Grizzly Bears", owner: p1)) }

    it "has the level 3 static ability only once it is level 3" do
      expect(casts_from_top?).to eq(false)

      level_up(ranger, { green: 2 }, { generic: { green: 1 }, green: 1 })
      expect(casts_from_top?).to eq(false)

      level_up(ranger, { green: 4 }, { generic: { green: 3 }, green: 1 })
      expect(casts_from_top?).to eq(true)
    end

    def attack_with(attacker)
      skip_to_combat!
      current_turn.declare_attackers!
      p1.declare_attacker(attacker:, target: p2)
      current_turn.attackers_declared!
      game.settle!
    end

    it "creates a Wolf when it enters" do
      expect(wolf.power).to eq(2)
    end

    it "puts no counter on an attacking creature at level 1" do
      bears = ResolvePermanent("Grizzly Bears", owner: p1)
      attack_with(bears)

      expect(bears.counters.of_type(Magic::Counters::Plus1Plus1).count).to eq(0)
    end

    it "puts a +1/+1 counter on an attacking creature at level 2" do
      bears = ResolvePermanent("Grizzly Bears", owner: p1)
      ranger.level_up!
      game.settle!
      attack_with(bears)

      expect(bears.counters.of_type(Magic::Counters::Plus1Plus1).count).to eq(1)
    end
  end
end
